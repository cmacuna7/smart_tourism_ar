import 'package:smart_tourism_ar/core/data/bd/ejecucion_local.dart';
import 'package:smart_tourism_ar/core/domain/puertos/reloj.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/pagina.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/visitas/data/datasources/local/visita_local_datasource.dart';
import 'package:smart_tourism_ar/features/visitas/domain/entities/visita.dart';
import 'package:smart_tourism_ar/features/visitas/domain/repositories/visita_repository.dart';

/// Visitas offline-first: SQLite como buffer y cola hacia el servidor.
final class VisitaRepositoryImpl implements VisitaRepository {
  const VisitaRepositoryImpl(this._local, this._reloj);

  final VisitaLocalDataSource _local;
  final Reloj _reloj;

  @override
  Future<Resultado<bool>> registrar(
    Visita visita, {
    required DateTime ventanaDesdeUtc,
  }) => ejecutarLocal(
    () => _local.registrar(visita, ventanaDesdeUtc: ventanaDesdeUtc),
  );

  @override
  Future<Resultado<Visita?>> obtenerUltima({
    required String usuarioId,
    required String atractivoId,
  }) => ejecutarLocal(
    () => _local.obtenerUltima(usuarioId: usuarioId, atractivoId: atractivoId),
  );

  @override
  Future<Resultado<Pagina<Visita>>> listar({
    required String usuarioId,
    String? cursor,
    int limite = 20,
  }) => ejecutarLocal(
    () => _local.listar(usuarioId: usuarioId, cursor: cursor, limite: limite),
  );

  @override
  Future<Resultado<void>> eliminar({
    required String usuarioId,
    required String visitaId,
  }) => ejecutarLocal(
    () => _local.eliminar(
      usuarioId: usuarioId,
      visitaId: visitaId,
      ahoraUtc: _reloj.ahoraUtc(),
    ),
  );
}
