import 'package:smart_tourism_ar/core/domain/value_objects/pagina.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/entities/reconocimiento.dart';

/// Persistencia e historial de reconocimientos (docs/03, sección 6.2).
abstract class ReconocimientoRepository {
  /// SQLite y cola de sincronización en una misma transacción.
  Future<Resultado<void>> registrar(Reconocimiento reconocimiento);

  Future<Resultado<Pagina<Reconocimiento>>> listar({
    required String usuarioId,
    String? cursor,
    int limite = 20,
  });
}
