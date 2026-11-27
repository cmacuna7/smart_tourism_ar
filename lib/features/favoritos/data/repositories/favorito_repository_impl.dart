import 'package:smart_tourism_ar/core/data/bd/ejecucion_local.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/pagina.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/favoritos/data/datasources/local/favorito_local_datasource.dart';
import 'package:smart_tourism_ar/features/favoritos/domain/entities/favorito.dart';
import 'package:smart_tourism_ar/features/favoritos/domain/repositories/favorito_repository.dart';

/// Favoritos offline-first: SQLite como buffer y cola hacia el servidor.
final class FavoritoRepositoryImpl implements FavoritoRepository {
  const FavoritoRepositoryImpl(this._local);

  final FavoritoLocalDataSource _local;

  @override
  Future<Resultado<void>> marcar(Favorito favorito) =>
      ejecutarLocal(() => _local.marcar(favorito));

  @override
  Future<Resultado<void>> desmarcar({
    required String usuarioId,
    required String atractivoId,
    required DateTime fechaUtc,
  }) => ejecutarLocal(
    () => _local.desmarcar(
      usuarioId: usuarioId,
      atractivoId: atractivoId,
      fechaUtc: fechaUtc,
    ),
  );

  @override
  Future<Resultado<bool>> esFavorito({
    required String usuarioId,
    required String atractivoId,
  }) => ejecutarLocal(
    () => _local.esFavorito(usuarioId: usuarioId, atractivoId: atractivoId),
  );

  @override
  Future<Resultado<Pagina<Favorito>>> listar({
    required String usuarioId,
    String? cursor,
    int limite = 50,
  }) => ejecutarLocal(
    () => _local.listar(usuarioId: usuarioId, cursor: cursor, limite: limite),
  );
}
