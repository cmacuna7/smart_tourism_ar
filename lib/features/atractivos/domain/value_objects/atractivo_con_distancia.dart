import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';

/// Atractivo junto con su distancia (Haversine) a un origen.
final class AtractivoConDistancia {
  const AtractivoConDistancia({
    required this.atractivo,
    required this.distanciaMetros,
  });

  final AtractivoTuristico atractivo;
  final double distanciaMetros;
}
