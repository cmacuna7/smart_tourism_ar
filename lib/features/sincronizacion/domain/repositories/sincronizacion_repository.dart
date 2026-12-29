import 'package:smart_tourism_ar/core/domain/value_objects/tipo_entidad_sync.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/sincronizacion/domain/value_objects/resumen_sincronizacion.dart';

/// Contrato de sincronización de la cola local (docs/03, sección 6.7).
abstract class SincronizacionRepository {
  /// Reintentos con backoff y conflictos según docs/02, sección 4.
  Future<Resultado<ResumenSincronizacion>> sincronizarPendientes(
    String usuarioId,
  );

  /// Completa cuando termina la ejecución de sincronización en curso (de
  /// inmediato si no hay ninguna). Solo espera: no devuelve `Resultado`.
  Future<void> esperarFin();

  Future<Resultado<void>> reintentarFallidas(String usuarioId);

  /// Adelanta a "ahora" el reintento de las `pendiente` cuyo último error fue
  /// de red o de timeout (no de cuota): se invoca al recuperar la conexión.
  Future<Resultado<void>> adelantarReintentosDeRed(String usuarioId);

  /// Instante del próximo reintento entre las operaciones `pendiente`, o
  /// `null` si no hay ninguna.
  Future<Resultado<DateTime?>> proximoVencimiento(String usuarioId);

  /// Total de operaciones en cola (cualquier estado).
  Stream<int> observarPendientes(String usuarioId);

  /// Ids de las operaciones en cola (cualquier estado) de una entidad.
  Future<Resultado<Set<String>>> idsPendientes({
    required String usuarioId,
    required TipoEntidadSync entidad,
  });
}
