import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/rutas/domain/entities/ruta.dart';
import 'package:smart_tourism_ar/features/rutas/domain/value_objects/solicitud_ruta.dart';

/// Contrato de rutas (docs/03, sección 6.4).
abstract class RutaRepository {
  /// Requiere conexión; guarda el resultado en `ruta_cache`.
  Future<Resultado<Ruta>> calcularRuta(SolicitudRuta solicitud);

  Future<Resultado<Ruta?>> obtenerUltimaRuta({
    required String usuarioId,
    required String atractivoId,
    required PerfilRuta perfil,
  });
}
