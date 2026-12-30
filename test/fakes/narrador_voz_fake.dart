import 'dart:async';

import 'package:smart_tourism_ar/features/atractivos/presentation/adaptadores/narrador_voz.dart';

/// Doble de [NarradorVoz] para pruebas (sin plugin ni motor TTS). Registra
/// las llamadas y permite simular fallos y eventos del motor.
class NarradorVozFake implements NarradorVoz {
  NarradorVozFake({this.pausaSoportada = true, this.fallo});

  /// Resultado de [admitePausa].
  bool pausaSoportada;

  /// Si no es `null`, [hablar] falla con este motivo.
  FalloNarracion? fallo;

  final StreamController<EstadoNarracion> _controlador =
      StreamController<EstadoNarracion>.broadcast();

  /// Textos recibidos por [hablar], en orden.
  final List<String> textosHablados = [];

  /// Si no es `null`, [hablar] espera a que se complete (no emite de forma
  /// síncrona, como el motor real).
  Completer<void>? compuertaHablar;

  int pausas = 0;
  int reanudaciones = 0;
  int detenciones = 0;
  int liberaciones = 0;
  bool _liberado = false;

  @override
  Stream<EstadoNarracion> get estado => _controlador.stream;

  /// Simula un evento del motor (p. ej. fin natural de la narración).
  void emitir(EstadoNarracion nuevo) {
    if (!_liberado) _controlador.add(nuevo);
  }

  @override
  Future<bool> admitePausa() async => pausaSoportada;

  @override
  Future<FalloNarracion?> hablar(String texto) async {
    textosHablados.add(texto);
    await compuertaHablar?.future;
    final motivo = fallo;
    emitir(motivo == null ? EstadoNarracion.narrando : EstadoNarracion.error);
    return motivo;
  }

  @override
  Future<void> pausar() async {
    pausas++;
    emitir(EstadoNarracion.pausado);
  }

  @override
  Future<void> reanudar() async {
    reanudaciones++;
    emitir(EstadoNarracion.narrando);
  }

  @override
  Future<void> detener() async {
    detenciones++;
    emitir(EstadoNarracion.inactivo);
  }

  @override
  Future<void> liberar() async {
    liberaciones++;
    if (_liberado) return;
    _liberado = true;
    await _controlador.close();
  }
}
