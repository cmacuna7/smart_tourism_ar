import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:smart_tourism_ar/core/logging/registro.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/adaptadores/narrador_voz.dart';

/// Idiomas que se intentan, por orden de preferencia (Ecuador, España,
/// español genérico).
const List<String> kIdiomasNarracion = ['es-EC', 'es-ES', 'es'];

/// Velocidad de lectura (0 a 1 en Android; 0.5 es la normal): algo más lenta
/// que la normal para una narración clara.
const double kVelocidadNarracion = 0.45;

/// Primer nivel de API de Android donde `pause` funciona (plan A-12).
const int kSdkMinimoPausa = 26;

/// Tope para leer el nivel de API con `getprop`.
const Duration kTimeoutLecturaSdk = Duration(seconds: 2);

/// Respuesta de éxito de `speak` en el plugin Android.
const int _speakExitoso = 1;

/// Lee el nivel de API de Android, o `null` si no se puede saber.
typedef LectorNivelSdk = Future<int?> Function();

/// Lee `ro.build.version.sdk` con `getprop` (sin dependencias adicionales).
/// Cualquier fallo devuelve `null` y la pausa se degrada a detener.
Future<int?> leerNivelSdkAndroid() async {
  if (kIsWeb || !Platform.isAndroid) return null;
  try {
    final resultado = await Process.run('getprop', const [
      'ro.build.version.sdk',
    ]).timeout(kTimeoutLecturaSdk);
    return int.tryParse(resultado.stdout.toString().trim());
  } on Exception catch (error) {
    Registro.error(
      'narracion.leer_sdk_excepcion',
      campos: {'tipo': error.runtimeType.toString()},
    );
    return null;
  }
}

/// Adaptador de [NarradorVoz] con `flutter_tts`: motor de voz del dispositivo
/// (funciona sin conexión si hay voz local). El texto narrado nunca se
/// registra en logs.
class NarradorVozFlutterTts implements NarradorVoz {
  NarradorVozFlutterTts({FlutterTts? tts, LectorNivelSdk? lectorNivelSdk})
    : _tts = tts ?? FlutterTts(),
      _lectorNivelSdk = lectorNivelSdk ?? leerNivelSdkAndroid;

  final FlutterTts _tts;
  final LectorNivelSdk _lectorNivelSdk;
  final StreamController<EstadoNarracion> _estado =
      StreamController<EstadoNarracion>.broadcast();

  Future<bool>? _preparacion;
  Future<bool>? _pausa;
  String? _textoActual;
  bool _liberado = false;

  @override
  Stream<EstadoNarracion> get estado => _estado.stream;

  @override
  Future<bool> admitePausa() => _pausa ??= _calcularAdmitePausa();

  Future<bool> _calcularAdmitePausa() async {
    final sdk = await _lectorNivelSdk();
    return sdk != null && sdk >= kSdkMinimoPausa;
  }

  @override
  Future<FalloNarracion?> hablar(String texto) async {
    if (_liberado) return FalloNarracion.fallo;
    final fallo = await _asegurarVoz();
    // Se pudo liberar mientras se preparaba el motor: no hablar (RF-05-E05).
    if (_liberado) return FalloNarracion.fallo;
    if (fallo != null) return _fallar(fallo);
    _textoActual = texto;
    try {
      final respuesta = await _tts.speak(texto);
      return respuesta == _speakExitoso ? null : _fallar(FalloNarracion.fallo);
    } on Exception catch (error) {
      return _fallarPor(error, 'narracion.speak_excepcion');
    }
  }

  @override
  Future<void> pausar() async {
    if (_liberado) return;
    try {
      await _tts.pause();
    } on Exception catch (error) {
      _registrar(error, 'narracion.pausa_excepcion');
    }
  }

  /// El plugin reanuda con la misma llamada que inicia la lectura.
  @override
  Future<void> reanudar() async {
    final texto = _textoActual;
    if (_liberado || texto == null) return;
    try {
      await _tts.speak(texto);
    } on Exception catch (error) {
      _registrar(error, 'narracion.reanudar_excepcion');
    }
  }

  @override
  Future<void> detener() async {
    if (_liberado) return;
    try {
      await _tts.stop();
    } on Exception catch (error) {
      _registrar(error, 'narracion.detener_excepcion');
    }
    _emitir(EstadoNarracion.inactivo);
  }

  @override
  Future<void> liberar() async {
    if (_liberado) return;
    _liberado = true;
    try {
      await _tts.stop();
    } on Exception catch (error) {
      _registrar(error, 'narracion.liberar_excepcion');
    }
    _tts
      ..setStartHandler(_ignorar)
      ..setCompletionHandler(_ignorar)
      ..setPauseHandler(_ignorar)
      ..setContinueHandler(_ignorar)
      ..setCancelHandler(_ignorar)
      ..setErrorHandler((_) {});
    await _estado.close();
  }

  /// Prepara el motor una sola vez y comprueba que hay voz en español.
  Future<FalloNarracion?> _asegurarVoz() async {
    try {
      final preparado = await (_preparacion ??= _preparar());
      if (preparado) return null;
      // Sin voz: no se cachea, por si el usuario la instala sin salir.
      _preparacion = null;
      return FalloNarracion.sinVoz;
    } on _SinMotor {
      _preparacion = null;
      return FalloNarracion.sinMotor;
    } on Exception catch (error) {
      _preparacion = null;
      _registrar(error, 'narracion.preparar_excepcion');
      return FalloNarracion.sinMotor;
    }
  }

  Future<bool> _preparar() async {
    final motores = await _tts.getEngines;
    if (motores is List && motores.isEmpty) throw const _SinMotor();
    final idioma = await _elegirIdioma();
    if (idioma == null) return false;
    await _tts.setLanguage(idioma);
    await _tts.setSpeechRate(kVelocidadNarracion);
    _registrarCallbacks();
    return true;
  }

  Future<String?> _elegirIdioma() async {
    for (final candidato in kIdiomasNarracion) {
      final disponible = await _tts.isLanguageAvailable(candidato);
      if (disponible == true || disponible == 1) return candidato;
    }
    return null;
  }

  void _registrarCallbacks() {
    _tts
      ..setStartHandler(() => _emitir(EstadoNarracion.narrando))
      ..setContinueHandler(() => _emitir(EstadoNarracion.narrando))
      ..setPauseHandler(() => _emitir(EstadoNarracion.pausado))
      ..setCompletionHandler(() => _emitir(EstadoNarracion.inactivo))
      ..setCancelHandler(() => _emitir(EstadoNarracion.inactivo))
      ..setErrorHandler((_) => _emitir(EstadoNarracion.error));
  }

  FalloNarracion _fallarPor(Exception error, String evento) {
    _registrar(error, evento);
    return _fallar(FalloNarracion.fallo);
  }

  FalloNarracion _fallar(FalloNarracion motivo) {
    _emitir(EstadoNarracion.error);
    return motivo;
  }

  void _emitir(EstadoNarracion nuevo) {
    if (!_liberado && !_estado.isClosed) _estado.add(nuevo);
  }

  void _registrar(Exception error, String evento) {
    Registro.error(evento, campos: {'tipo': error.runtimeType.toString()});
  }

  static void _ignorar() {}
}

class _SinMotor implements Exception {
  const _SinMotor();
}
