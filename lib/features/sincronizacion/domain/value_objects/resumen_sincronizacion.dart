/// Resultado de una ejecución de sincronización.
final class ResumenSincronizacion {
  const ResumenSincronizacion({
    required this.enviadas,
    required this.pendientes,
    required this.fallidas,
  });

  final int enviadas;
  final int pendientes;
  final int fallidas;
}
