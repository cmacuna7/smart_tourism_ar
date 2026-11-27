import 'package:smart_tourism_ar/core/domain/value_objects/coordenada.dart';
import 'package:smart_tourism_ar/features/rutas/domain/entities/ruta.dart';

/// Petición de cálculo de ruta. Añade `usuarioId` respecto a docs/03 6.4:
/// la caché local de rutas pertenece a un usuario (`ruta_cache.usuario_id`).
final class SolicitudRuta {
  const SolicitudRuta({
    required this.usuarioId,
    required this.origen,
    required this.atractivoDestinoId,
    required this.destino,
    required this.perfil,
  });

  final String usuarioId;
  final Coordenada origen;
  final String atractivoDestinoId;
  final Coordenada destino;
  final PerfilRuta perfil;
}
