/// Punto geográfico (docs/03, sección 2). Dart puro.
final class Coordenada {
  const Coordenada({required this.latitud, required this.longitud})
    : assert(latitud >= -90 && latitud <= 90, 'Latitud fuera de -90..90'),
      assert(
        longitud >= -180 && longitud <= 180,
        'Longitud fuera de -180..180',
      );

  /// Grados, -90..90.
  final double latitud;

  /// Grados, -180..180.
  final double longitud;

  @override
  bool operator ==(Object other) =>
      other is Coordenada &&
      other.latitud == latitud &&
      other.longitud == longitud;

  @override
  int get hashCode => Object.hash(latitud, longitud);
}
