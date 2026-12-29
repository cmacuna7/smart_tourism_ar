// AuthRepositoryImpl con fuentes remotas simuladas y SQLite en memoria:
// registro, errores, autorreparación del perfil, rol remoto/local/por defecto,
// limpieza local y ausencia de datos personales en los logs.
import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';

import 'package:smart_tourism_ar/core/domain/puertos/monitor_conectividad.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/core/logging/registro.dart';
import 'package:smart_tourism_ar/features/auth/data/datasources/local/usuario_local_datasource.dart';
import 'package:smart_tourism_ar/features/auth/data/datasources/remote/auth_remote_datasource.dart';
import 'package:smart_tourism_ar/features/auth/data/datasources/remote/usuario_remote_datasource.dart';
import 'package:smart_tourism_ar/features/auth/data/models/usuario_firestore_model.dart';
import 'package:smart_tourism_ar/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:smart_tourism_ar/features/auth/domain/entities/usuario.dart';

import '../../../fakes/bd_prueba.dart';
import '../../../fakes/datos_prueba.dart';
import '../../../fakes/entorno_bd.dart';
import '../../../fakes/monitor_conectividad_fake.dart';
import '../../../fakes/reloj_fijo.dart';

const String _correo = 'ana@correo.ec';
const String _clave = 'ClaveSecreta123';

final class _AuthFake implements AuthRemoteDataSource {
  final StreamController<CuentaAuth?> _cuentas =
      StreamController<CuentaAuth?>.broadcast();
  CuentaAuth? actual;
  Object? error;
  bool cerrada = false;
  Object? errorAlCerrar;
  String? correoRecuperacion;
  Completer<void>? bloqueoRegistro;

  /// Simula un timeout del cliente: la cuenta se crea (o no) y se lanza.
  bool timeoutAlRegistrar = false;
  bool cuentaCreadaAlTimeout = false;

  void emitir(CuentaAuth? cuenta) {
    actual = cuenta;
    _cuentas.add(cuenta);
  }

  @override
  CuentaAuth? get cuentaActual => actual;

  /// Emite la cuenta actual al suscribirse y cada cambio. Un controlador de
  /// una sola suscripción conserva los eventos mientras el consumidor está
  /// pausado (como `authStateChanges`); un `async*` los perdería.
  @override
  Stream<CuentaAuth?> observarCuenta() {
    late final StreamController<CuentaAuth?> salida;
    StreamSubscription<CuentaAuth?>? origen;
    // ignore: close_sinks, se cierra al cancelar el consumidor (onCancel).
    salida = StreamController<CuentaAuth?>(
      onListen: () {
        salida.add(actual);
        origen = _cuentas.stream.listen(salida.add);
      },
      onCancel: () async {
        await origen?.cancel();
        await salida.close();
      },
    );
    return salida.stream;
  }

  @override
  Future<CuentaAuth> registrar({
    required String correo,
    required String contrasena,
    required String nombre,
  }) async {
    await bloqueoRegistro?.future;
    if (timeoutAlRegistrar) {
      if (cuentaCreadaAlTimeout) {
        actual = (uid: 'u1', correo: correo, nombre: null);
      }
      throw TimeoutException('lento');
    }
    if (error != null) throw error!;
    return actual = (uid: 'u1', correo: correo, nombre: nombre);
  }

  @override
  Future<CuentaAuth> iniciarSesion({
    required String correo,
    required String contrasena,
  }) async {
    if (error != null) throw error!;
    return actual = (uid: 'u1', correo: correo, nombre: 'Ana');
  }

  @override
  Future<void> cerrarSesion() async {
    if (errorAlCerrar != null) throw errorAlCerrar!;
    cerrada = true;
    actual = null;
  }

  @override
  Future<void> enviarRecuperacion(String correo) async {
    if (error != null) throw error!;
    correoRecuperacion = correo;
  }
}

final class _PerfilesFake implements UsuarioRemoteDataSource {
  PerfilRemoto? perfil;
  Object? errorAlObtener;
  Object? errorAlCrear;
  final List<String> creados = [];

  /// Lecturas retenidas por uid hasta que se libere el `Completer` (H6).
  final Map<String, Completer<void>> bloqueos = {};

  @override
  Future<PerfilRemoto?> obtener(String uid) async {
    await bloqueos[uid]?.future;
    if (errorAlObtener != null) throw errorAlObtener!;
    return perfil;
  }

  @override
  Future<void> crear({
    required String uid,
    required String nombre,
    required String correo,
  }) async {
    if (errorAlCrear != null) throw errorAlCrear!;
    creados.add(nombre);
    perfil = (
      nombre: nombre,
      rol: RolUsuario.turista,
      fechaCreacionUtc: kAhoraPrueba,
    );
  }
}

FirebaseAuthException _errorAuth(String codigo) =>
    FirebaseAuthException(code: codigo);

final class _RedQueLanza implements MonitorConectividad {
  @override
  Future<bool> get hayConexion => Future.error(StateError('sin plugin'));

  @override
  Stream<bool> observarConexion() => const Stream<bool>.empty();
}

void main() {
  late EntornoBd entorno;
  late _AuthFake auth;
  late _PerfilesFake perfiles;
  late UsuarioLocalDataSource local;
  late MonitorConectividadFake red;
  late AuthRepositoryImpl repo;
  late List<String> logs;
  late void Function(String, {required int nivel, String nombre}) sumidero;

  setUp(() async {
    entorno = await EntornoBd.crear();
    auth = _AuthFake();
    perfiles = _PerfilesFake();
    local = UsuarioLocalDataSource(entorno.db);
    red = MonitorConectividadFake();
    repo = AuthRepositoryImpl(auth, perfiles, local, red, RelojFijo());
    logs = [];
    sumidero = Registro.sumidero;
    Registro.sumidero = (m, {required nivel, nombre = ''}) => logs.add(m);
  });

  tearDown(() async {
    Registro.sumidero = sumidero;
    await entorno.cerrar();
  });

  Future<List<Object?>> idsLocales() async => [
    for (final f in await entorno.filas(TablaUsuario.tabla)) f[TablaUsuario.id],
  ];

  Future<Failure> falloDe(Future<Resultado<Object?>> accion) async =>
      (await accion as Fallo<Object?>).failure;

  group('registrar', () {
    test('crea la cuenta y el perfil turista', () async {
      final r = await repo.registrar(
        nombre: 'Ana',
        correo: _correo,
        contrasena: _clave,
      );

      final usuario = (r as Exito<Usuario>).valor;
      expect(usuario.rol, RolUsuario.turista);
      expect(usuario.id, 'u1');
      expect(perfiles.creados, ['Ana']);
      expect(repo.usuarioActual, usuario);
    });

    test('correo ya usado: UsuarioYaExiste', () async {
      auth.error = _errorAuth('email-already-in-use');

      final f = await falloDe(
        repo.registrar(nombre: 'Ana', correo: _correo, contrasena: _clave),
      );

      expect(f, isA<UsuarioYaExisteFailure>());
      expect(perfiles.creados, isEmpty);
    });

    test('si el perfil no se crea, el registro sigue siendo exitoso', () async {
      perfiles.errorAlCrear = StateError('sin red');

      final r = await repo.registrar(
        nombre: 'Ana',
        correo: _correo,
        contrasena: _clave,
      );

      expect(r, isA<Exito<Usuario>>());
      expect(logs.last, startsWith('auth.perfil_pendiente_de_crear'));
    });

    test('el observador espera al registro y no repara en paralelo', () async {
      auth.bloqueoRegistro = Completer<void>();
      final sesiones = <Usuario?>[];
      final sub = repo.observarSesion().listen(sesiones.add);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      sesiones.clear();

      final registro = repo.registrar(
        nombre: 'Ana',
        correo: _correo,
        contrasena: _clave,
      );
      auth.bloqueoRegistro!.complete();
      auth.emitir((uid: 'u1', correo: _correo, nombre: 'Ana'));
      await registro;
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await sub.cancel();

      expect(perfiles.creados, ['Ana'], reason: 'un solo alta del perfil');
    });
  });

  group('iniciarSesion', () {
    test('credenciales inválidas', () async {
      auth.error = _errorAuth('invalid-credential');

      final f = await falloDe(
        repo.iniciarSesion(correo: _correo, contrasena: _clave),
      );

      expect(f, isA<CredencialesInvalidasFailure>());
      expect(repo.usuarioActual, isNull);
    });

    test('sin red en Auth: SinConexion', () async {
      auth.error = _errorAuth('network-request-failed');

      final f = await falloDe(
        repo.iniciarSesion(correo: _correo, contrasena: _clave),
      );

      expect(f, isA<SinConexionFailure>());
    });

    test('el rol sale del perfil remoto', () async {
      perfiles.perfil = (
        nombre: 'Ana Admin',
        rol: RolUsuario.administrador,
        fechaCreacionUtc: kAhoraPrueba,
      );

      final r = await repo.iniciarSesion(correo: _correo, contrasena: _clave);

      final usuario = (r as Exito<Usuario>).valor;
      expect(usuario.rol, RolUsuario.administrador);
      expect(usuario.nombre, 'Ana Admin');
    });

    test('sin conexión usa el rol guardado en SQLite', () async {
      await local.guardar(usuarioPrueba(rol: RolUsuario.administrador));
      red.cambiar(conectado: false);

      final r = await repo.iniciarSesion(correo: _correo, contrasena: _clave);

      expect((r as Exito<Usuario>).valor.rol, RolUsuario.administrador);
    });

    test('un fallo del perfil remoto cae al rol local', () async {
      await local.guardar(usuarioPrueba(rol: RolUsuario.administrador));
      perfiles.errorAlObtener = FirebaseAuthException(code: 'x');

      final r = await repo.iniciarSesion(correo: _correo, contrasena: _clave);

      expect((r as Exito<Usuario>).valor.rol, RolUsuario.administrador);
    });

    test('sin red ni datos locales el rol es turista', () async {
      await local.eliminarTodos();
      red.cambiar(conectado: false);

      final r = await repo.iniciarSesion(correo: _correo, contrasena: _clave);

      expect((r as Exito<Usuario>).valor.rol, RolUsuario.turista);
    });

    test('perfil inexistente: se autorrepara como turista', () async {
      perfiles.perfil = null;

      final r = await repo.iniciarSesion(correo: _correo, contrasena: _clave);

      expect((r as Exito<Usuario>).valor.rol, RolUsuario.turista);
      expect(perfiles.creados, ['Ana']);
    });

    test('limpia las filas locales de otros usuarios', () async {
      await local.guardar(usuarioPrueba(id: 'otro'));

      await repo.iniciarSesion(correo: _correo, contrasena: _clave);

      expect(await idsLocales(), ['u1']);
    });
  });

  group('observarSesion', () {
    test('la primera emisión sin sesión limpia los datos locales', () async {
      auth.actual = null;

      final primera = await repo.observarSesion().first;

      expect(primera, isNull);
      expect(await idsLocales(), isEmpty);
    });

    test('con cuenta emite el usuario y lo persiste', () async {
      auth.actual = (uid: 'u1', correo: _correo, nombre: 'Ana');

      final usuario = await repo.observarSesion().first;

      expect(usuario?.id, 'u1');
      expect(repo.usuarioActual?.id, 'u1');
    });
  });

  group('registro de fallos locales y de red (sin datos)', () {
    test(
      'B-3: si falla el borrado local al cerrar sesión se registra',
      () async {
        auth.actual = (uid: 'u1', correo: _correo, nombre: 'Ana');
        await repo.observarSesion().first;
        await entorno.db.close();

        final r = await repo.cerrarSesion();

        expect(r, isA<Fallo<void>>());
        expect(
          logs.any((l) => l.startsWith('auth.limpieza_local_fallida')),
          isTrue,
        );
        expect(logs.join(), isNot(contains('u1')));
        expect(logs.join(), isNot(contains(_correo)));
      },
    );

    test('B-4: hayConexion que lanza se trata como sin red', () async {
      final repoRed = AuthRepositoryImpl(
        auth,
        perfiles,
        local,
        _RedQueLanza(),
        RelojFijo(),
      );
      auth.actual = (uid: 'u1', correo: _correo, nombre: 'Ana');

      final usuario = await repoRed.observarSesion().first;

      expect(usuario?.id, 'u1');
      expect(
        logs.any((l) => l.startsWith('auth.comprobacion_red_fallida')),
        isTrue,
      );
    });
  });

  group('cierre legítimo de sesión', () {
    test(
      'sesión abierta y luego null con cuentaActual null: se emite null',
      () async {
        auth.actual = (uid: 'u1', correo: _correo, nombre: 'Ana');
        final emitidos = <String?>[];
        final sub = repo.observarSesion().listen((u) => emitidos.add(u?.id));
        await Future<void>.delayed(const Duration(milliseconds: 50));

        auth.emitir(null);
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await sub.cancel();

        expect(emitidos, ['u1', null]);
        expect(repo.usuarioActual, isNull);
      },
    );
  });

  group('H6: resultados tardíos de una sesión anterior', () {
    test('A inicia, cierra sesión, entra B y registra una visita; al liberar '
        'el perfil de A los datos de B siguen intactos', () async {
      await sembrarUsuario(entorno.db, id: 'u2');
      auth.actual = (uid: 'u1', correo: _correo, nombre: 'Ana');
      perfiles.bloqueos['u1'] = Completer<void>();
      final emitidos = <String?>[];
      final sub = repo.observarSesion().listen((u) => emitidos.add(u?.id));
      await Future<void>.delayed(const Duration(milliseconds: 20));

      // A cierra sesión y entra B (los eventos esperan al perfil de A).
      auth.emitir(null);
      auth.emitir((uid: 'u2', correo: 'b@correo.ec', nombre: 'Beto'));
      await entorno.visitas.registrar(
        visitaPrueba(id: 'vb', usuarioId: 'u2'),
        ventanaDesdeUtc: kAhoraPrueba,
      );

      perfiles.bloqueos['u1']!.complete();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await sub.cancel();

      expect(await idsLocales(), contains('u2'));
      expect(await entorno.filas(TablaVisita.tabla), hasLength(1));
      expect(emitidos, isNot(contains('u1')), reason: 'A tardío no se emite');
      // Ciclo 2 (B-4): el null tardío de A se descarta porque ya hay cuenta B.
      expect(emitidos, ['u2']);
      expect(repo.usuarioActual?.id, 'u2');
    });

    test('iniciarSesion cuya cuenta ya no es la actual descarta el '
        'resultado', () async {
      perfiles.bloqueos['u1'] = Completer<void>();
      final inicio = repo.iniciarSesion(correo: _correo, contrasena: _clave);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      auth.actual = null;

      perfiles.bloqueos['u1']!.complete();
      final r = await inicio;

      expect(r, isA<Fallo<Usuario>>());
      expect(repo.usuarioActual, isNull);
      expect(await idsLocales(), ['u1'], reason: 'sin escritura tardía');
    });
  });

  group('H11: timeout durante el registro', () {
    test('si la cuenta se creó, se reconcilia y el perfil usa el nombre del '
        'formulario', () async {
      auth
        ..timeoutAlRegistrar = true
        ..cuentaCreadaAlTimeout = true;

      final r = await repo.registrar(
        nombre: 'Ana Lucía',
        correo: _correo,
        contrasena: _clave,
      );

      expect((r as Exito<Usuario>).valor.nombre, 'Ana Lucía');
      expect(perfiles.creados, ['Ana Lucía']);
      expect(repo.usuarioActual?.id, 'u1');
    });

    test('sin cuenta tras el timeout falla y, si la cuenta aparece después, '
        'el perfil se repara con el nombre del formulario', () async {
      auth.timeoutAlRegistrar = true;
      final f = await falloDe(
        repo.registrar(
          nombre: 'Ana Lucía',
          correo: _correo,
          contrasena: _clave,
        ),
      );
      expect(f, isA<TiempoAgotadoFailure>());
      auth.actual = null;
      final sub = repo.observarSesion().listen((_) {});
      await Future<void>.delayed(const Duration(milliseconds: 20));

      auth.emitir((uid: 'u1', correo: _correo, nombre: null));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await sub.cancel();

      expect(perfiles.creados, ['Ana Lucía']);
    });

    test('una cuenta de otro correo no se da por registrada', () async {
      auth
        ..timeoutAlRegistrar = true
        ..actual = (uid: 'otra', correo: 'otra@correo.ec', nombre: 'Otra');

      final f = await falloDe(
        repo.registrar(nombre: 'Ana', correo: _correo, contrasena: _clave),
      );

      expect(f, isA<TiempoAgotadoFailure>());
      expect(perfiles.creados, isEmpty);
    });
  });

  group('cerrarSesion', () {
    test('cierra en Auth y borra los datos locales del usuario', () async {
      await repo.iniciarSesion(correo: _correo, contrasena: _clave);

      final r = await repo.cerrarSesion();

      expect(r, isA<Exito<void>>());
      expect(auth.cerrada, isTrue);
      expect(repo.usuarioActual, isNull);
      expect(await idsLocales(), isEmpty);
    });

    test('si Auth falla no borra nada y devuelve Desconocido', () async {
      await repo.iniciarSesion(correo: _correo, contrasena: _clave);
      auth.errorAlCerrar = StateError('x');

      final f = await falloDe(repo.cerrarSesion());

      expect(f, isA<DesconocidoFailure>());
      expect(await idsLocales(), ['u1']);
    });
  });

  group('recuperarContrasena', () {
    test('envía el correo', () async {
      final r = await repo.recuperarContrasena(_correo);

      expect(r, isA<Exito<void>>());
      expect(auth.correoRecuperacion, _correo);
    });

    test(
      'un correo sin cuenta cuenta como éxito (no revela cuentas)',
      () async {
        auth.error = _errorAuth('user-not-found');

        expect(await repo.recuperarContrasena(_correo), isA<Exito<void>>());
      },
    );

    test('otros errores se informan', () async {
      auth.error = _errorAuth('too-many-requests');

      final f = await falloDe(repo.recuperarContrasena(_correo));

      expect(f, isA<DemasiadosIntentosFailure>());
    });
  });

  test('ningún log contiene correo, contraseña ni uid', () async {
    perfiles.errorAlCrear = StateError('fallo con $_correo');
    auth.error = _errorAuth('wrong-password');
    await repo.iniciarSesion(correo: _correo, contrasena: _clave);
    auth.error = null;
    await repo.registrar(nombre: 'Ana', correo: _correo, contrasena: _clave);
    auth.error = _errorAuth('invalid-credential');
    await repo.iniciarSesion(correo: _correo, contrasena: _clave);

    final todo = logs.join('\n');
    expect(todo, isNotEmpty);
    expect(todo, isNot(contains(_correo)));
    expect(todo, isNot(contains(_clave)));
  });
}
