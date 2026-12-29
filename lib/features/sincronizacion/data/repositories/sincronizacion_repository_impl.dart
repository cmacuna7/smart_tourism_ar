import 'package:smart_tourism_ar/core/data/bd/ejecucion_local.dart';
import 'package:smart_tourism_ar/core/data/cola/cola_sincronizacion_local_datasource.dart';
import 'package:smart_tourism_ar/core/domain/puertos/reloj.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/tipo_entidad_sync.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/sincronizacion/data/sincronizador_pendientes.dart';
import 'package:smart_tourism_ar/features/sincronizacion/domain/repositories/sincronizacion_repository.dart';
import 'package:smart_tourism_ar/features/sincronizacion/domain/value_objects/resumen_sincronizacion.dart';

/// Implementación local de la sincronización: cola SQLite + sincronizador.
final class SincronizacionRepositoryImpl implements SincronizacionRepository {
  const SincronizacionRepositoryImpl(
    this._cola,
    this._sincronizador,
    this._reloj,
  );

  final ColaSincronizacionLocalDataSource _cola;
  final SincronizadorPendientes _sincronizador;
  final Reloj _reloj;

  @override
  Future<Resultado<ResumenSincronizacion>> sincronizarPendientes(
    String usuarioId,
  ) async {
    try {
      return await ejecutarLocal(() async {
        final enviadas = await _sincronizador.sincronizar(usuarioId);
        final conteo = await _cola.contar(usuarioId);
        return ResumenSincronizacion(
          enviadas: enviadas,
          pendientes: conteo.pendientes,
          fallidas: conteo.fallidas,
        );
      });
    } on Object {
      // Ninguna excepción cruza hacia domain.
      return const Fallo(DesconocidoFailure());
    }
  }

  @override
  Future<void> esperarFin() => _sincronizador.esperarFin();

  @override
  Future<Resultado<void>> reintentarFallidas(String usuarioId) {
    return ejecutarLocal(
      () => _cola.reintentarFallidas(usuarioId, _reloj.ahoraUtc()),
    );
  }

  @override
  Future<Resultado<void>> adelantarReintentosDeRed(String usuarioId) {
    _sincronizador.olvidarTimeouts();
    return ejecutarLocal(
      () => _cola.adelantarReintentosDeRed(usuarioId, _reloj.ahoraUtc()),
    );
  }

  @override
  Future<Resultado<DateTime?>> proximoVencimiento(String usuarioId) =>
      ejecutarLocal(() => _cola.proximoVencimiento(usuarioId));

  @override
  Stream<int> observarPendientes(String usuarioId) =>
      _cola.observarTotal(usuarioId);

  @override
  Future<Resultado<Set<String>>> idsPendientes({
    required String usuarioId,
    required TipoEntidadSync entidad,
  }) => ejecutarLocal(() => _cola.idsPorEntidad(usuarioId, entidad));
}
