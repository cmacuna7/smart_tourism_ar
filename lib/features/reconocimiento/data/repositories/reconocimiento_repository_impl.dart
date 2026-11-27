import 'package:smart_tourism_ar/core/data/bd/ejecucion_local.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/pagina.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/reconocimiento/data/datasources/local/reconocimiento_local_datasource.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/entities/reconocimiento.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/repositories/reconocimiento_repository.dart';

/// Persistencia local de reconocimientos con cola de sincronización.
final class ReconocimientoRepositoryImpl implements ReconocimientoRepository {
  const ReconocimientoRepositoryImpl(this._local);

  final ReconocimientoLocalDataSource _local;

  @override
  Future<Resultado<void>> registrar(Reconocimiento reconocimiento) =>
      ejecutarLocal(() => _local.registrar(reconocimiento));

  @override
  Future<Resultado<Pagina<Reconocimiento>>> listar({
    required String usuarioId,
    String? cursor,
    int limite = 20,
  }) => ejecutarLocal(
    () => _local.listar(usuarioId: usuarioId, cursor: cursor, limite: limite),
  );
}
