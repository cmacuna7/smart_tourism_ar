import 'package:smart_tourism_ar/features/atractivos/data/datasources/local/atractivo_local_datasource.dart';
import 'package:smart_tourism_ar/features/atractivos/data/semilla/atractivos_semilla.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/value_objects/resumen_refresco.dart';

/// Carga la semilla de los 5 atractivos en SQLite (pruebas y desarrollo).
/// Es idempotente: usa el mismo upsert por versión que el refresco remoto y no
/// mueve el cursor de sincronización del catálogo.
Future<ResumenRefresco> precargarSemilla(
  AtractivoLocalDataSource local,
  DateTime ahoraUtc,
) {
  return local.aplicarLote(atractivosSemilla, sincronizadoUtc: ahoraUtc);
}
