import 'package:smart_tourism_ar/core/data/bd/fechas_sqlite.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:sqflite/sqflite.dart';

/// Clave del cursor de sincronización incremental del catálogo: un instante
/// del servidor, nunca del reloj del dispositivo (plan 5.3).
const String kClaveCursorCatalogo = 'ultima_sync_catalogo_utc';

/// Metadatos de sincronización (tabla `metadatos_sync`, sin claves foráneas).
final class MetadatosSyncLocalDataSource {
  const MetadatosSyncLocalDataSource(this._db);

  final Database _db;

  Future<DateTime?> leerFecha(String clave) async {
    final filas = await _db.query(
      TablaMetadatosSync.tabla,
      columns: [TablaMetadatosSync.valor],
      where: '${TablaMetadatosSync.clave} = ?',
      whereArgs: [clave],
    );
    if (filas.isEmpty) return null;
    return fechaDeSql(filas.first[TablaMetadatosSync.valor]! as String);
  }

  /// Avanza la fecha solo si [candidata] es posterior a la guardada. Debe
  /// llamarse con el `txn` del lote para que avance con él, de forma atómica.
  static Future<void> avanzarFechaEn(
    DatabaseExecutor txn,
    String clave,
    DateTime candidata,
  ) async {
    final filas = await txn.query(
      TablaMetadatosSync.tabla,
      columns: [TablaMetadatosSync.valor],
      where: '${TablaMetadatosSync.clave} = ?',
      whereArgs: [clave],
    );
    final texto = fechaASql(candidata);
    if (filas.isEmpty) {
      await txn.insert(TablaMetadatosSync.tabla, {
        TablaMetadatosSync.clave: clave,
        TablaMetadatosSync.valor: texto,
      });
      return;
    }
    final actual = filas.first[TablaMetadatosSync.valor]! as String;
    if (texto.compareTo(actual) <= 0) return;
    await txn.update(
      TablaMetadatosSync.tabla,
      {TablaMetadatosSync.valor: texto},
      where: '${TablaMetadatosSync.clave} = ?',
      whereArgs: [clave],
    );
  }
}
