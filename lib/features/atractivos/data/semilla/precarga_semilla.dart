import 'package:smart_tourism_ar/core/logging/registro.dart';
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

/// Precarga del arranque (MVP, CLAUDE.md sección 8): solo si la tabla local
/// está vacía, de forma atómica y sin mover el cursor, de modo que el primer
/// refresco remoto descarga todo y la semilla nunca pisa datos descargados ni
/// resucita bajas lógicas. Un fallo se registra (sin datos personales) y no
/// impide arrancar. Devuelve `true` si insertó la semilla.
Future<bool> precargarSemillaSiVacio(
  AtractivoLocalDataSource local,
  DateTime ahoraUtc,
) async {
  try {
    final resumen = await local.aplicarLoteSiVacia(
      atractivosSemilla,
      sincronizadoUtc: ahoraUtc,
    );
    return resumen != null;
  } on Object catch (error) {
    Registro.error(
      'semilla.precarga_fallida',
      campos: {'tipo': error.runtimeType.toString()},
    );
    return false;
  }
}
