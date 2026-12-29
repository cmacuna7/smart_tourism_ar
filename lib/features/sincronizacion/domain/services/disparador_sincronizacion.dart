import 'dart:async';

import 'package:smart_tourism_ar/core/domain/puertos/monitor_conectividad.dart';
import 'package:smart_tourism_ar/core/domain/puertos/reloj.dart';
import 'package:smart_tourism_ar/core/logging/registro.dart';
import 'package:smart_tourism_ar/features/auth/domain/entities/usuario.dart';

/// Espera mínima del temporizador de reintentos y su tope: tras `n` pasadas
/// seguidas sin enviar nada el suelo es `min(5 s x 2^n, 300 s)` (N-1), para no
/// reintentar cada pocos segundos con la red caída o la cuota agotada.
const Duration kEsperaMinimaTemporizador = Duration(seconds: 5);
const Duration kEsperaMaximaTemporizador = Duration(seconds: 300);

/// Los disparos del temporizador solo envían pendientes; el catálogo se
/// refresca en ellos únicamente si pasó este tiempo desde el último refresco.
const Duration kIntervaloRefrescoCatalogo = Duration(minutes: 15);

/// Exponente máximo útil del suelo (5 s x 2^6 ya supera el tope).
const int _exponenteMaximoSuelo = 6;

/// Resultado de una pasada: operaciones enviadas y si el catálogo se refrescó
/// con éxito (solo entonces cuenta como último refresco).
typedef ResultadoPasada = ({int enviadas, bool catalogoRefrescado});

/// Tarea de sincronización. Con `conCatalogo` también refresca el catálogo.
typedef TareaSincronizacion = Future<ResultadoPasada> Function({
  required bool conCatalogo,
});

/// Decide cuándo sincronizar (plan 5.3): al iniciar sesión o arrancar con una
/// sesión abierta, al cambiar la red, al escribir un dato local, al volver a
/// primer plano (quien lo observa llama a [solicitar]) y al vencer el próximo
/// reintento de la cola (un único temporizador).
///
/// Dart puro: solo usa puertos. [_sincronizar] es la tarea a lanzar (enviar
/// pendientes y refrescar el catálogo); nunca lanza hacia fuera.
///
/// Concurrencia (H5): la marca de "en curso" se activa antes de cualquier
/// `await`; una petición que llega mientras la tarea se ejecuta se recuerda y
/// se atiende después, en serie (no se pierde ni se solapa).
final class DisparadorSincronizacion {
  DisparadorSincronizacion({
    required this._sesion,
    required this._conectividad,
    required this._sincronizar,
    this._escrituras,
    this._proximoVencimiento,
    this._reloj,
    this._alRecuperarRed,
  });

  final Stream<Usuario?> _sesion;
  final MonitorConectividad _conectividad;
  final TareaSincronizacion _sincronizar;

  /// Avisos de escrituras locales nuevas (opcional).
  final Stream<void>? _escrituras;

  /// Próximo reintento pendiente de la cola; junto con [_reloj] activa el
  /// temporizador (opcional).
  final Future<DateTime?> Function()? _proximoVencimiento;
  final Reloj? _reloj;

  /// Se invoca al recuperar la red, antes de sincronizar (adelanta los
  /// reintentos que esperaban por un fallo de red).
  final Future<void> Function()? _alRecuperarRed;

  StreamSubscription<Usuario?>? _suscripcionSesion;
  StreamSubscription<bool>? _suscripcionRed;
  StreamSubscription<void>? _suscripcionEscrituras;
  Timer? _temporizador;
  bool _hayUsuario = false;
  bool _enCurso = false;
  bool _repetir = false;
  bool _refrescarCatalogo = false;
  bool _adelantarRed = false;
  bool _comprobandoRed = false;
  bool _desdeTemporizador = false;
  bool _enSegundoPlano = false;
  int _sinAvance = 0;
  DateTime? _ultimoRefresco;

  /// Empieza a escuchar. Idempotente.
  void iniciar() {
    _suscripcionSesion ??= _sesion.listen(
      _alCambiarSesion,
      onError: (Object _) => Registro.aviso('sincronizacion.sesion_con_error'),
    );
    _suscripcionEscrituras ??= _escrituras?.listen(
      (_) => unawaited(_pedir(catalogo: false)),
      onError: (Object _) =>
          Registro.aviso('sincronizacion.escrituras_con_error'),
    );
  }

  /// Sincroniza ahora (enviar pendientes y refrescar el catálogo) si hay
  /// sesión, red y la app está en primer plano. Es la entrada de los eventos
  /// (sesión, red, escritura local, primer plano): reinicia el backoff global.
  /// Si ya hay una tarea ejecutándose, pide una repetición en serie y vuelve;
  /// si solo se está comprobando la red, esa misma tarea cubre la petición.
  Future<void> solicitar() => _pedir(catalogo: true);

  /// Una escritura local pide enviar, no refrescar el catálogo.
  Future<void> _pedir({required bool catalogo}) {
    _sinAvance = 0;
    if (catalogo) _refrescarCatalogo = true;
    return _solicitar();
  }

  /// Segundo plano (S-13): se cancela el temporizador y no se sincroniza.
  void pausar() {
    _enSegundoPlano = true;
    _temporizador?.cancel();
    _temporizador = null;
  }

  /// Vuelta a primer plano desde segundo plano: Android no avisa de los
  /// cambios de red en segundo plano, así que se adelantan los reintentos de
  /// red igual que ante un evento. Un `inactive` -> `resumed` no hace nada.
  Future<void> reanudar() {
    if (!_enSegundoPlano) return Future<void>.value();
    _enSegundoPlano = false;
    _adelantarRed = true;
    return solicitar();
  }

  Future<void> _solicitar() async {
    if (!_hayUsuario || _enSegundoPlano) return;
    if (_enCurso) {
      // Solo se descarta mientras se comprueba la red: esa misma tarea cubre
      // la petición. En cualquier otro punto (tarea o reprogramación) se repite.
      if (!_comprobandoRed) _repetir = true;
      return;
    }
    _enCurso = true;
    final vencio = _desdeTemporizador;
    _desdeTemporizador = false;
    try {
      do {
        final ejecutada = await _ejecutarEnSerie();
        if (ejecutada) {
          await _reprogramarTemporizador();
        } else if (vencio) {
          _programarAlSuelo(contar: true);
        }
      } while (_repetir && _hayUsuario && !_enSegundoPlano);
    } on Object catch (error) {
      _registrarFallo(error);
      _programarAlSuelo(contar: false);
    } finally {
      _enCurso = false;
    }
  }

  Future<void> detener() async {
    _hayUsuario = false;
    _temporizador?.cancel();
    _temporizador = null;
    await _suscripcionSesion?.cancel();
    await _suscripcionRed?.cancel();
    await _suscripcionEscrituras?.cancel();
    _suscripcionSesion = null;
    _suscripcionRed = null;
    _suscripcionEscrituras = null;
  }

  /// Ejecuta la tarea y la repite mientras lleguen peticiones durante ella.
  /// Devuelve `true` si llegó a ejecutarla al menos una vez.
  Future<bool> _ejecutarEnSerie() async {
    var ejecutada = false;
    do {
      _repetir = false;
      if (!await _hayRed()) break;
      ejecutada = true;
      await _ejecutarTarea();
    } while (_repetir && _hayUsuario && !_enSegundoPlano);
    return ejecutada;
  }

  Future<bool> _hayRed() async {
    _comprobandoRed = true;
    try {
      return await _conectividad.hayConexion;
    } finally {
      _comprobandoRed = false;
    }
  }

  Future<void> _ejecutarTarea() async {
    final conCatalogo = _refrescarCatalogo;
    _refrescarCatalogo = false;
    try {
      await _adelantarSiHaceFalta();
      final pasada = await _sincronizar(conCatalogo: conCatalogo);
      if (conCatalogo && pasada.catalogoRefrescado) {
        _ultimoRefresco = _reloj?.ahoraUtc();
      }
      _sinAvance = pasada.enviadas > 0 ? 0 : _sinAvance + 1;
    } on Object catch (error) {
      _sinAvance++;
      _registrarFallo(error);
    }
  }

  /// Consume la marca de red recuperada y adelanta los reintentos justo antes
  /// de enviar (también los de una entrada que estaba en vuelo durante el
  /// evento). Un fallo aquí no impide sincronizar.
  Future<void> _adelantarSiHaceFalta() async {
    if (!_adelantarRed) return;
    _adelantarRed = false;
    try {
      await _alRecuperarRed?.call();
    } on Object catch (error) {
      _registrarFallo(error);
    }
  }

  /// Un único temporizador, al menor reintento pendiente de la cola y nunca
  /// antes del suelo del backoff global.
  Future<void> _reprogramarTemporizador() async {
    final proximo = _proximoVencimiento;
    final reloj = _reloj;
    if (proximo == null || reloj == null) return;
    final cuando = await proximo();
    _temporizador?.cancel();
    _temporizador = null;
    if (cuando == null || !_hayUsuario || _enSegundoPlano) return;
    final espera = cuando.difference(reloj.ahoraUtc());
    final suelo = _suelo();
    _temporizador = Timer(
      espera < suelo ? suelo : espera,
      _alVencerTemporizador,
    );
  }

  /// Si no se pudo leer la cola o no había red al vencer el temporizador, no se
  /// deja la cola parada: se reintenta al suelo actual del backoff (que crece
  /// con `contar`). Solo si el disparador tiene temporizador.
  void _programarAlSuelo({required bool contar}) {
    if (_proximoVencimiento == null || _reloj == null) return;
    if (!_hayUsuario || _enSegundoPlano) return;
    if (contar) _sinAvance++;
    _temporizador?.cancel();
    _temporizador = Timer(_suelo(), _alVencerTemporizador);
  }

  Duration _suelo() {
    final exponente = _sinAvance < _exponenteMaximoSuelo
        ? _sinAvance
        : _exponenteMaximoSuelo;
    final suelo = kEsperaMinimaTemporizador * (1 << exponente);
    return suelo > kEsperaMaximaTemporizador
        ? kEsperaMaximaTemporizador
        : suelo;
  }

  /// El temporizador solo envía pendientes y no reinicia el backoff; el
  /// catálogo se refresca si pasó el intervalo.
  void _alVencerTemporizador() {
    _temporizador = null;
    _desdeTemporizador = true;
    final reloj = _reloj;
    final ultimo = _ultimoRefresco;
    if (reloj != null &&
        (ultimo == null ||
            reloj.ahoraUtc().difference(ultimo) >=
                kIntervaloRefrescoCatalogo)) {
      _refrescarCatalogo = true;
    }
    unawaited(_solicitar());
  }

  void _registrarFallo(Object error) => Registro.aviso(
    'sincronizacion.disparo_fallido',
    campos: {'tipo': error.runtimeType.toString()},
  );

  void _alCambiarSesion(Usuario? usuario) {
    _hayUsuario = usuario != null;
    if (!_hayUsuario) {
      _temporizador?.cancel();
      _temporizador = null;
      unawaited(_suscripcionRed?.cancel());
      _suscripcionRed = null;
      return;
    }
    _suscripcionRed ??= _conectividad.observarConexion().listen(
      _alCambiarRed,
      onError: (Object _) => Registro.aviso('sincronizacion.red_con_error'),
    );
    unawaited(solicitar());
  }

  void _alCambiarRed(bool conectado) {
    if (!conectado) return;
    _adelantarRed = true;
    unawaited(solicitar());
  }
}
