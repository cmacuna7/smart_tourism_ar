import 'dart:async';

import 'package:smart_tourism_ar/core/data/bd/ejecucion_local.dart';
import 'package:smart_tourism_ar/core/data/firebase/ejecucion_firebase.dart';
import 'package:smart_tourism_ar/core/domain/puertos/monitor_conectividad.dart';
import 'package:smart_tourism_ar/core/domain/puertos/reloj.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/core/logging/registro.dart';
import 'package:smart_tourism_ar/core/utils/validadores.dart';
import 'package:smart_tourism_ar/features/auth/data/datasources/local/usuario_local_datasource.dart';
import 'package:smart_tourism_ar/features/auth/data/datasources/remote/auth_remote_datasource.dart';
import 'package:smart_tourism_ar/features/auth/data/datasources/remote/usuario_remote_datasource.dart';
import 'package:smart_tourism_ar/features/auth/data/models/usuario_firestore_model.dart';
import 'package:smart_tourism_ar/features/auth/domain/entities/usuario.dart';
import 'package:smart_tourism_ar/features/auth/domain/repositories/auth_repository.dart';

/// Nombre de reserva cuando ni Auth ni el correo aportan uno.
const String kNombreTuristaPorDefecto = 'Turista';

/// Autenticación con Firebase Auth y perfil en Firestore (docs/03, 5.4).
///
/// - El rol sale de `usuarios/{uid}`; sin conexión, de SQLite; si no hay
///   ninguno, `turista` (mínimo privilegio).
/// - Si falta el documento de perfil (la creación falló tras el registro) se
///   recrea en el siguiente inicio de sesión (autorreparación).
/// - Cada llamada de red lleva un timeout de 10 s y las excepciones del SDK
///   se traducen a `Failure` sin detalles internos.
/// - Nunca se registran correos, tokens ni contraseñas.
final class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl(
    this._auth,
    this._perfiles,
    this._local,
    this._conectividad,
    this._reloj,
  );

  final AuthRemoteDataSource _auth;
  final UsuarioRemoteDataSource _perfiles;
  final UsuarioLocalDataSource _local;
  final MonitorConectividad _conectividad;
  final Reloj _reloj;

  Usuario? _usuario;
  bool _primeraEmision = true;

  /// Nombre y correo del último registro cuyo resultado se perdió por un
  /// timeout (H11): si la cuenta aparece más tarde, el perfil se repara con el
  /// nombre del formulario y no con el correo.
  ({String correo, String nombre})? _registroPendiente;

  /// Mientras un registro está en curso, el observador espera a que termine
  /// para ver el perfil definitivo (y no autorreparar en paralelo).
  Completer<void>? _registroEnCurso;

  @override
  Usuario? get usuarioActual => _usuario;

  @override
  Stream<Usuario?> observarSesion() =>
      _auth.observarCuenta().asyncExpand(_resolverSesion);

  @override
  Future<Resultado<Usuario>> registrar({
    required String nombre,
    required String correo,
    required String contrasena,
  }) async {
    final registro = _registroEnCurso = Completer<void>();
    try {
      return await _registrar(nombre, correo, contrasena);
    } finally {
      _registroEnCurso = null;
      registro.complete();
    }
  }

  @override
  Future<Resultado<Usuario>> iniciarSesion({
    required String correo,
    required String contrasena,
  }) async {
    final cuenta = await ejecutarFirebase(
      () => _auth.iniciarSesion(correo: correo, contrasena: contrasena),
    );
    switch (cuenta) {
      case Fallo(:final failure):
        return Fallo(failure);
      case Exito(:final valor):
        return _sesionAbierta(await _abrirSesion(valor));
    }
  }

  /// `null` indica que la sesión cambió mientras se cargaba el perfil: el
  /// resultado tardío se descartó (H6).
  Resultado<Usuario> _sesionAbierta(Usuario? usuario) =>
      usuario == null ? const Fallo(DesconocidoFailure()) : Exito(usuario);

  @override
  Future<Resultado<void>> cerrarSesion() async {
    final id = _usuario?.id ?? _auth.cuentaActual?.uid;
    final cierre = await ejecutarFirebase(_auth.cerrarSesion);
    if (cierre is Fallo) return const Fallo(DesconocidoFailure());
    _usuario = null;
    return _borrarDatosLocales(id);
  }

  @override
  Future<Resultado<void>> recuperarContrasena(String correo) async {
    final envio = await ejecutarFirebase(
      () => _auth.enviarRecuperacion(correo),
    );
    // Sin revelar si la cuenta existe: "usuario no encontrado" es un éxito.
    if (envio case Fallo(failure: CredencialesInvalidasFailure())) {
      return const Exito(null);
    }
    return envio;
  }

  Future<Resultado<Usuario>> _registrar(
    String nombre,
    String correo,
    String contrasena,
  ) async {
    _registroPendiente = null;
    final cuenta = await ejecutarFirebase(
      () => _auth.registrar(
        correo: correo,
        contrasena: contrasena,
        nombre: nombre,
      ),
    );
    switch (cuenta) {
      case Fallo(:final failure):
        return _reconciliarTrasFallo(failure, nombre, correo);
      case Exito(:final valor):
        return _completarRegistro(valor, nombre, correo);
    }
  }

  /// Tras un timeout la cuenta puede haberse creado igualmente (H11): si
  /// `cuentaActual` es la del formulario, el registro se da por hecho y se
  /// repara el perfil con el nombre escrito; si no, se recuerda el nombre por
  /// si la cuenta aparece más tarde.
  Future<Resultado<Usuario>> _reconciliarTrasFallo(
    Failure failure,
    String nombre,
    String correo,
  ) async {
    if (failure is! TiempoAgotadoFailure) return Fallo(failure);
    _registroPendiente = (correo: correo, nombre: nombre);
    final cuenta = _auth.cuentaActual;
    if (cuenta == null || !_mismoCorreo(cuenta.correo, correo)) {
      return Fallo(failure);
    }
    return _completarRegistro(cuenta, nombre, correo);
  }

  bool _mismoCorreo(String? a, String b) =>
      a != null && a.trim().toLowerCase() == b.trim().toLowerCase();

  Future<Resultado<Usuario>> _completarRegistro(
    CuentaAuth cuenta,
    String nombre,
    String correo,
  ) async {
    _registroPendiente = null;
    final usuario = Usuario(
      id: cuenta.uid,
      nombre: nombre,
      correo: cuenta.correo ?? correo,
      rol: RolUsuario.turista,
      fechaCreacionUtc: _reloj.ahoraUtc(),
    );
    await _crearPerfilSiFalla(usuario);
    return _sesionAbierta(await _fijarUsuario(usuario));
  }

  /// La creación del perfil puede fallar sin invalidar la cuenta: se repara
  /// al iniciar sesión de nuevo (docs/03, 5.4).
  Future<void> _crearPerfilSiFalla(Usuario usuario) async {
    final creado = await ejecutarFirebase(
      () => _perfiles.crear(
        uid: usuario.id,
        nombre: usuario.nombre,
        correo: usuario.correo,
      ),
    );
    if (creado is Fallo) Registro.aviso('auth.perfil_pendiente_de_crear');
  }

  Stream<Usuario?> _resolverSesion(CuentaAuth? cuenta) async* {
    await _registroEnCurso?.future;
    // Evento "sin sesión" atrasado: si ya hay otra cuenta, no se limpia nada ni
    // se emite `null` (evita un cierre de sesión falso y borrar datos de B).
    if (cuenta == null && _auth.cuentaActual != null) return;
    final inicio = _primeraEmision;
    _primeraEmision = false;
    if (cuenta == null) {
      _usuario = null;
      if (inicio) await _intentarLocal(_local.eliminarTodos);
      yield null;
      return;
    }
    final usuario = await _abrirSesion(cuenta);
    // Un perfil tardío de una sesión ya cambiada no se emite: el siguiente
    // evento de Auth traerá el estado vigente.
    if (usuario != null) yield usuario;
  }

  /// Carga el usuario, lo persiste localmente y limpia filas de otros uids.
  /// `null` si la sesión cambió durante la carga.
  Future<Usuario?> _abrirSesion(CuentaAuth cuenta) async {
    final usuario = await _cargarUsuario(cuenta);
    return _fijarUsuario(usuario);
  }

  /// Solo persiste y fija al usuario si su cuenta sigue siendo la actual de
  /// Auth, comprobado antes de cada efecto (H6): un perfil que tarda (red
  /// lenta) podría llegar tras un cierre de sesión y un inicio de otro usuario
  /// y, sin la comprobación, borraría sus datos locales.
  Future<Usuario?> _fijarUsuario(Usuario usuario) async {
    if (!_esCuentaActual(usuario.id)) return null;
    await _intentarLocal(() => _local.guardar(usuario));
    if (!_esCuentaActual(usuario.id)) return null;
    await _intentarLocal(() => _local.eliminarTodosExcepto(usuario.id));
    if (!_esCuentaActual(usuario.id)) return null;
    _usuario = usuario;
    return usuario;
  }

  bool _esCuentaActual(String uid) => _auth.cuentaActual?.uid == uid;

  Future<Usuario> _cargarUsuario(CuentaAuth cuenta) async {
    final correo = cuenta.correo ?? '';
    final perfil = await _leerPerfilRemoto(cuenta);
    if (perfil != null) return _deDatos(cuenta, correo, perfil);
    final local = await _leerLocal(cuenta.uid, correo);
    return local ?? _predeterminado(cuenta, correo);
  }

  /// `null` si no hay red o la lectura falla; en ese caso manda lo local.
  Future<PerfilRemoto?> _leerPerfilRemoto(CuentaAuth cuenta) async {
    if (!await _hayRed()) return null;
    final lectura = await ejecutarFirebase(() => _perfiles.obtener(cuenta.uid));
    switch (lectura) {
      case Fallo():
        return null;
      case Exito(valor: final perfil?):
        return perfil;
      case Exito():
        return _repararPerfil(cuenta);
    }
  }

  /// El documento no existe: se recrea como `turista` y se usa ese perfil.
  Future<PerfilRemoto?> _repararPerfil(CuentaAuth cuenta) async {
    final nombre = _nombrePendienteDe(cuenta) ?? _nombreDe(cuenta);
    _registroPendiente = null;
    final usuario = Usuario(
      id: cuenta.uid,
      nombre: nombre,
      correo: cuenta.correo ?? '',
      rol: RolUsuario.turista,
      fechaCreacionUtc: _reloj.ahoraUtc(),
    );
    await _crearPerfilSiFalla(usuario);
    return (
      nombre: nombre,
      rol: RolUsuario.turista,
      fechaCreacionUtc: usuario.fechaCreacionUtc,
    );
  }

  Usuario _deDatos(CuentaAuth cuenta, String correo, PerfilRemoto perfil) =>
      Usuario(
        id: cuenta.uid,
        nombre: perfil.nombre,
        correo: correo,
        rol: perfil.rol,
        fechaCreacionUtc: perfil.fechaCreacionUtc,
      );

  Usuario _predeterminado(CuentaAuth cuenta, String correo) => Usuario(
    id: cuenta.uid,
    nombre: _nombreDe(cuenta),
    correo: correo,
    rol: RolUsuario.turista,
    fechaCreacionUtc: _reloj.ahoraUtc(),
  );

  Future<Usuario?> _leerLocal(String uid, String correo) async {
    final lectura = await ejecutarLocal(
      () => _local.obtener(uid, correo: correo),
    );
    return switch (lectura) {
      Exito(:final valor) => valor,
      Fallo() => null,
    };
  }

  String? _nombrePendienteDe(CuentaAuth cuenta) {
    final pendiente = _registroPendiente;
    if (pendiente == null || !_mismoCorreo(cuenta.correo, pendiente.correo)) {
      return null;
    }
    return pendiente.nombre;
  }

  /// Nombre de Auth, o la parte local del correo, o un valor de reserva; acotado
  /// a la longitud máxima del perfil.
  String _nombreDe(CuentaAuth cuenta) {
    final deAuth = cuenta.nombre?.trim() ?? '';
    final deCorreo = (cuenta.correo ?? '').split('@').first.trim();
    final elegido = deAuth.isNotEmpty ? deAuth : deCorreo;
    if (elegido.isEmpty) return kNombreTuristaPorDefecto;
    return elegido.length > kLongitudMaximaNombre
        ? elegido.substring(0, kLongitudMaximaNombre)
        : elegido;
  }

  /// Un fallo al consultar la red cuenta como "sin red" (solo se registra el
  /// tipo de la excepción).
  Future<bool> _hayRed() async {
    try {
      return await _conectividad.hayConexion;
    } on Object catch (error) {
      Registro.aviso(
        'auth.comprobacion_red_fallida',
        campos: {'tipo': error.runtimeType.toString()},
      );
      return false;
    }
  }

  Future<Resultado<void>> _borrarDatosLocales(String? id) async {
    final borrado = await ejecutarLocal(() async {
      if (id == null) {
        if (_auth.cuentaActual == null) await _local.eliminarTodos();
        return;
      }
      await _local.eliminar(id);
      // Si ya entró otra cuenta, sus datos no se tocan.
      if (_auth.cuentaActual == null) await _local.eliminarTodosExcepto(id);
    });
    if (borrado is Fallo) Registro.aviso('auth.limpieza_local_fallida');
    return borrado.when<Resultado<void>>(
      exito: (_) => const Exito(null),
      fallo: (_) => const Fallo(DesconocidoFailure()),
    );
  }

  /// La persistencia local es de mejor esfuerzo en el flujo de sesión: un fallo
  /// se registra (sin datos) y no impide la sesión.
  Future<void> _intentarLocal(Future<void> Function() accion) async {
    final resultado = await ejecutarLocal(accion);
    if (resultado is Fallo) Registro.aviso('auth.persistencia_local_fallida');
  }
}
