import 'package:flutter/widgets.dart';

/// Traduce el ciclo de vida de la app para el disparador de sincronización
/// (H5, S-13): al pasar a segundo plano se pausa (sin temporizador) y al
/// volver a primer plano se reanuda. Vive en `app/di` porque `domain` no
/// conoce Flutter.
final class ObservadorCicloVida with WidgetsBindingObserver {
  ObservadorCicloVida({required this.alVolver, required this.alSalir});

  final void Function() alVolver;
  final void Function() alSalir;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        alVolver();
      case AppLifecycleState.paused || AppLifecycleState.hidden:
        alSalir();
      case AppLifecycleState.inactive || AppLifecycleState.detached:
        break;
    }
  }
}
