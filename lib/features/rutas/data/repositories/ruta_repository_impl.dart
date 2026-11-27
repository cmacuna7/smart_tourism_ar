import 'package:smart_tourism_ar/core/data/bd/ejecucion_local.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/rutas/data/datasources/local/ruta_cache_local_datasource.dart';
import 'package:smart_tourism_ar/features/rutas/data/datasources/remote/ruta_remote_datasource.dart';
import 'package:smart_tourism_ar/features/rutas/domain/entities/ruta.dart';
import 'package:smart_tourism_ar/features/rutas/domain/repositories/ruta_repository.dart';
import 'package:smart_tourism_ar/features/rutas/domain/value_objects/solicitud_ruta.dart';

/// Rutas: se calculan en línea y la última queda en caché local.
final class RutaRepositoryImpl implements RutaRepository {
  const RutaRepositoryImpl(this._remoto, this._cache);

  final RutaRemoteDataSource _remoto;
  final RutaCacheLocalDataSource _cache;

  @override
  Future<Resultado<Ruta>> calcularRuta(SolicitudRuta solicitud) async {
    final calculada = await _remoto.calcular(solicitud);
    if (calculada case Exito(:final valor)) {
      // La caché es un dato derivado y recalculable: si falla al guardar, la
      // ruta recién calculada se devuelve igualmente.
      await ejecutarLocal(
        () => _cache.guardar(valor, usuarioId: solicitud.usuarioId),
      );
    }
    return calculada;
  }

  @override
  Future<Resultado<Ruta?>> obtenerUltimaRuta({
    required String usuarioId,
    required String atractivoId,
    required PerfilRuta perfil,
  }) => ejecutarLocal(
    () => _cache.obtenerUltima(
      usuarioId: usuarioId,
      atractivoId: atractivoId,
      perfil: perfil,
    ),
  );
}
