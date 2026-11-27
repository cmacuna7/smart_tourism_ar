import 'dart:math' as math;

import 'package:smart_tourism_ar/core/domain/value_objects/coordenada.dart';

/// Radio medio de la Tierra en metros.
const double kRadioTierraMetros = 6371000;

/// Distancia de círculo máximo entre dos coordenadas (fórmula de Haversine).
double distanciaHaversineMetros(Coordenada a, Coordenada b) {
  final dLat = _aRadianes(b.latitud - a.latitud);
  final dLon = _aRadianes(b.longitud - a.longitud);
  final h =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(_aRadianes(a.latitud)) *
          math.cos(_aRadianes(b.latitud)) *
          math.pow(math.sin(dLon / 2), 2);
  // El redondeo puede dejar `h` apenas fuera de 0..1 (puntos antípodas) y
  // `asin` devolvería NaN.
  final acotado = h.toDouble().clamp(0.0, 1.0);
  return 2 * kRadioTierraMetros * math.asin(math.sqrt(acotado));
}

double _aRadianes(double grados) => grados * math.pi / 180;
