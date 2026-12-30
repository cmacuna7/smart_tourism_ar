import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/adaptadores/narrador_voz.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/viewmodels/atractivos_dependencias.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/viewmodels/estado_control_narracion.dart';

/// ViewModel de la narración de un atractivo (RF-05), por id y `autoDispose`.
/// La ficha lo mantiene vivo mientras está en la pila y la futura `ArPage`
/// comparte la misma instancia. Al desecharse detiene la voz (RF-05-E05) y
/// cancela la suscripción al motor. El texto narrado no se registra en logs.
final narracionViewModelProvider = NotifierProvider.autoDispose
    .family<NarracionViewModel, EstadoControlNarracion, String>(
      NarracionViewModel.new,
    );

class NarracionViewModel extends Notifier<EstadoControlNarracion> {
  NarracionViewModel(this.id);

  final String id;

  late NarradorVoz _narrador;

  /// Hay un `hablar` en vuelo: ignora el doble toque antes de `onStart`.
  bool _hablando = false;

  @override
  EstadoControlNarracion build() {
    _narrador = ref.watch(narradorVozProvider);
    final suscripcion = _narrador.estado.listen(_alCambiarElMotor);
    ref.onDispose(() {
      unawaited(suscripcion.cancel());
      unawaited(_narrador.detener());
    });
    return const EstadoControlNarracion();
  }

  void _alCambiarElMotor(EstadoNarracion nuevo) {
    if (!ref.mounted) return;
    final base = state.conFase(nuevo);
    state = switch (nuevo) {
      EstadoNarracion.narrando => base.conAviso(null),
      EstadoNarracion.error when state.aviso == null => base.conAviso(
        AvisoNarracion.error,
      ),
      _ => base,
    };
  }

  /// Lee [texto] en voz alta. Un texto vacío se ignora: la página ya
  /// deshabilita "Escuchar" y explica por qué (RF-05-E04).
  Future<void> reproducir(String texto) async {
    if (_hablando || state.fase == EstadoNarracion.narrando) return;
    if (texto.trim().isEmpty) return;
    _hablando = true;
    state = state.conAviso(null);
    final fallo = await _narrador
        .hablar(texto)
        .whenComplete(() => _hablando = false);
    if (!ref.mounted) return;
    if (fallo == null) {
      // Optimista: cubre el hueco entre `hablar` y el `onStart` del motor.
      if (state.fase != EstadoNarracion.pausado) {
        state = state.conFase(EstadoNarracion.narrando);
      }
      return;
    }
    state = state.conFase(EstadoNarracion.error).conAviso(_avisoDe(fallo));
  }

  /// Pausa; en API 24-25 (sin pausa real) se degrada a detener con aviso.
  Future<void> pausar() async {
    if (state.fase != EstadoNarracion.narrando) return;
    if (await _narrador.admitePausa()) {
      await _narrador.pausar();
      return;
    }
    await _narrador.detener();
    if (!ref.mounted) return;
    state = state
        .conFase(EstadoNarracion.inactivo)
        .conAviso(AvisoNarracion.pausaNoDisponible);
  }

  Future<void> reanudar() async {
    if (state.fase != EstadoNarracion.pausado) return;
    await _narrador.reanudar();
  }

  Future<void> detener() async {
    state = state.conAviso(null);
    await _narrador.detener();
  }

  AvisoNarracion _avisoDe(FalloNarracion fallo) => switch (fallo) {
    FalloNarracion.sinVoz => AvisoNarracion.sinVoz,
    FalloNarracion.sinMotor => AvisoNarracion.sinMotor,
    FalloNarracion.fallo => AvisoNarracion.error,
  };
}
