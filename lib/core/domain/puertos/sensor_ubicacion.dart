import 'package:smart_tourism_ar/core/domain/value_objects/coordenada.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';

/// Ubicación del dispositivo (docs/03, sección 6.8).
abstract class SensorUbicacion {
  /// Falla con `PermisoDenegadoFailure` o `UbicacionNoDisponibleFailure`.
  Future<Resultado<Coordenada>> obtenerUbicacionActual();

  /// El consumidor debe cancelar la suscripción al salir de la pantalla.
  Stream<Coordenada> observarUbicacion();
}
