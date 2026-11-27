import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';

/// Tamaño del lote de lectura incremental (docs/03, sección 3.1).
const int kTamanoLoteCatalogo = 100;

/// Fuente remota del catálogo (Firestore, en una fase posterior). Contrato
/// mínimo para compilar y probar el repositorio; sin importar el SDK.
///
/// La implementación traduce las excepciones del SDK a `Failure`
/// (`SinConexionFailure`, `TiempoAgotadoFailure`, ...) y usa timeout explícito.
abstract class AtractivoRemoteDataSource {
  /// Documentos con `fechaActualizacionUtc >= desdeUtc`, ordenados por
  /// `fechaActualizacionUtc` y luego id, a partir del documento posterior a
  /// [despuesDeId] (incluye los inactivos).
  Future<Resultado<List<AtractivoTuristico>>> obtenerLote({
    DateTime? desdeUtc,
    String? despuesDeId,
    int limite = kTamanoLoteCatalogo,
  });

  /// Escritura de administrador con control optimista por `version`;
  /// `ConflictoFailure` si no coincide. Devuelve el documento confirmado.
  Future<Resultado<AtractivoTuristico>> guardar(AtractivoTuristico atractivo);

  /// Baja lógica; devuelve el documento confirmado.
  Future<Resultado<AtractivoTuristico>> desactivar({
    required String id,
    required int versionEsperada,
  });
}
