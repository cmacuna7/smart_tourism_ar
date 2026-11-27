// ignore_for_file: avoid_print
/// Utilidades de medición para las pruebas etiquetadas `rendimiento`.
final class Medicion {
  Medicion(this.nombre, List<int> microsegundos)
    : _ordenadas = [...microsegundos]..sort();

  final String nombre;
  final List<int> _ordenadas;

  int get muestras => _ordenadas.length;

  /// Percentil `p` (0..100) en milisegundos.
  double percentilMs(double p) {
    final indice = ((p / 100) * (_ordenadas.length - 1)).round();
    return _ordenadas[indice] / 1000;
  }

  double get maxMs => _ordenadas.last / 1000;

  double get totalMs => _ordenadas.fold<int>(0, (a, b) => a + b) / 1000;

  /// Operaciones por segundo si se ejecutaron en serie.
  double get opsPorSegundo => muestras / (totalMs / 1000);

  void imprimir() => print(
    'RENDIMIENTO $nombre: n=$muestras p50=${percentilMs(50).toStringAsFixed(2)} ms '
    'p95=${percentilMs(95).toStringAsFixed(2)} ms '
    'p99=${percentilMs(99).toStringAsFixed(2)} ms '
    'max=${maxMs.toStringAsFixed(2)} ms '
    'total=${totalMs.toStringAsFixed(1)} ms '
    '(${opsPorSegundo.toStringAsFixed(0)} ops/s)',
  );
}

/// Mide cada ejecución de [accion] `veces` veces.
Future<Medicion> medir(
  String nombre,
  int veces,
  Future<void> Function(int indice) accion,
) async {
  final tiempos = <int>[];
  final reloj = Stopwatch();
  for (var i = 0; i < veces; i++) {
    reloj
      ..reset()
      ..start();
    await accion(i);
    reloj.stop();
    tiempos.add(reloj.elapsedMicroseconds);
  }
  return Medicion(nombre, tiempos);
}

/// Mide el tiempo total de [accion] y lo informa como una sola muestra.
Future<Medicion> medirUna(String nombre, Future<void> Function() accion) async {
  final reloj = Stopwatch()..start();
  await accion();
  reloj.stop();
  return Medicion(nombre, [reloj.elapsedMicroseconds]);
}
