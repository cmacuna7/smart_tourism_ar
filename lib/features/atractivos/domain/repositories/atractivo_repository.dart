import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/imagen_atractivo.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/value_objects/archivo_subida.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/value_objects/filtro_catalogo.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/value_objects/resumen_refresco.dart';

/// Contrato del catálogo (docs/03, sección 6.3).
abstract class AtractivoRepository {
  /// Lectura offline-first: siempre desde SQLite.
  Future<Resultado<List<AtractivoTuristico>>> obtenerCatalogo({
    FiltroCatalogo filtro = const FiltroCatalogo(),
  });

  Future<Resultado<AtractivoTuristico>> obtenerPorId(String id);

  Future<Resultado<AtractivoTuristico>> obtenerPorEtiqueta(
    String etiquetaModelo,
  );

  /// Refresco incremental remoto a SQLite. `SinConexionFailure` o
  /// `TiempoAgotadoFailure` conservan la caché.
  Future<Resultado<ResumenRefresco>> refrescarCatalogo();

  /// Administración (RF-09): requiere conexión. `ConflictoFailure` si la
  /// versión está desactualizada.
  Future<Resultado<AtractivoTuristico>> guardar(AtractivoTuristico atractivo);

  Future<Resultado<void>> desactivar({
    required String id,
    required int versionEsperada,
  });

  Future<Resultado<ImagenAtractivo>> subirImagen({
    required String atractivoId,
    required ArchivoSubida archivo,
  });
}
