import 'package:smart_tourism_ar/core/domain/puertos/sensor_ubicacion.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/coordenada.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';

final class SensorUbicacionFake implements SensorUbicacion {
  SensorUbicacionFake(this.ubicacion);

  /// `null` simula ubicación no disponible.
  Coordenada? ubicacion;

  @override
  Future<Resultado<Coordenada>> obtenerUbicacionActual() async {
    final actual = ubicacion;
    if (actual == null) return const Fallo(UbicacionNoDisponibleFailure());
    return Exito(actual);
  }

  @override
  Stream<Coordenada> observarUbicacion() {
    final actual = ubicacion;
    return actual == null ? const Stream.empty() : Stream.value(actual);
  }
}
