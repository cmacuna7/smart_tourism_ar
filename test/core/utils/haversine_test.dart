import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/coordenada.dart';
import 'package:smart_tourism_ar/core/utils/haversine.dart';

void main() {
  const quito = Coordenada(latitud: -0.2201, longitud: -78.5121);

  test('la distancia a sí mismo es cero', () {
    expect(distanciaHaversineMetros(quito, quito), 0);
  });

  test('un grado de latitud mide unos 111,19 km', () {
    const a = Coordenada(latitud: 0, longitud: 0);
    const b = Coordenada(latitud: 1, longitud: 0);
    expect(distanciaHaversineMetros(a, b), closeTo(111195, 10));
  });

  test('es simétrica', () {
    const mitad = Coordenada(latitud: -0.0022, longitud: -78.4558);
    expect(
      distanciaHaversineMetros(quito, mitad),
      closeTo(distanciaHaversineMetros(mitad, quito), 1e-9),
    );
  });

  test('Centro Histórico a la Mitad del Mundo ronda los 24 km', () {
    const mitad = Coordenada(latitud: -0.0022, longitud: -78.4558);
    expect(
      distanciaHaversineMetros(quito, mitad),
      inInclusiveRange(23000, 26000),
    );
  });

  test('los puntos antípodas dan media circunferencia, nunca NaN', () {
    const mediaCircunferencia = 3.141592653589793 * kRadioTierraMetros;
    for (var lat = -89.0; lat <= 89.0; lat += 7.3) {
      for (var lon = -179.0; lon < 0; lon += 13.7) {
        final a = Coordenada(latitud: lat, longitud: lon);
        final b = Coordenada(latitud: -lat, longitud: lon + 180);
        final d = distanciaHaversineMetros(a, b);
        expect(d.isNaN, isFalse, reason: '$lat,$lon');
        expect(d, closeTo(mediaCircunferencia, 1), reason: '$lat,$lon');
      }
    }
  });
}
