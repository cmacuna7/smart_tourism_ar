import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';

/// Tamaño del lote de lectura incremental (docs/03, sección 3.1).
const int kTamanoLoteCatalogo = 100;

/// Posición en el orden `(fechaActualizacionUtc, id)` del catálogo remoto.
/// Cursor compuesto (hallazgo N4): la fecha sola no basta, porque un lote de
/// siembra comparte la misma `fechaActualizacionUtc` y el id solo no ubica el
/// documento en el orden.
typedef CursorCatalogo = ({DateTime fechaUtc, String id});

/// Fuente remota del catálogo (Firestore: `AtractivoFirestoreDataSource`).
/// El contrato no importa el SDK.
///
/// La implementación traduce las excepciones del SDK a `Failure`
/// (`SinConexionFailure`, `TiempoAgotadoFailure`, ...) y usa timeout explícito.
abstract class AtractivoRemoteDataSource {
  /// Documentos con `fechaActualizacionUtc >= desdeUtc`, ordenados por
  /// `(fechaActualizacionUtc, id)`, a partir del documento posterior a
  /// [despuesDe] (incluye los inactivos). Devuelve hasta [limite] documentos
  /// válidos: los inválidos se omiten sin abortar el lote (hallazgo N5), así que
  /// una lista con menos de [limite] elementos significa que no hay más.
  Future<Resultado<List<AtractivoTuristico>>> obtenerLote({
    DateTime? desdeUtc,
    CursorCatalogo? despuesDe,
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
