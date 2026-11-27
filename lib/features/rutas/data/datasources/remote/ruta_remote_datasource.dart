import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/rutas/domain/entities/ruta.dart';
import 'package:smart_tourism_ar/features/rutas/domain/value_objects/solicitud_ruta.dart';

/// Fuente remota de rutas (OSRM con Dio, en una fase posterior). Contrato
/// mínimo para compilar y probar el repositorio; sin importar Dio.
///
/// La implementación aplica timeouts explícitos, traduce las excepciones y
/// códigos de OSRM a `Failure` (docs/03, sección 5.1) y valida la respuesta.
abstract class RutaRemoteDataSource {
  Future<Resultado<Ruta>> calcular(SolicitudRuta solicitud);
}
