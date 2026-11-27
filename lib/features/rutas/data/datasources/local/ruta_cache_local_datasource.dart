import 'package:smart_tourism_ar/core/data/bd/conversiones_sql.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/coordenada.dart';
import 'package:smart_tourism_ar/features/rutas/data/models/ruta_model.dart';
import 'package:smart_tourism_ar/features/rutas/domain/entities/ruta.dart';
import 'package:sqflite/sqflite.dart';

/// Caché local de la última ruta por usuario, destino y perfil (S-01).
final class RutaCacheLocalDataSource {
  const RutaCacheLocalDataSource(this._db);

  final Database _db;

  /// La última ruta sustituye a la anterior (`UNIQUE`): `DELETE` + `INSERT`
  /// en una transacción corta, sin `INSERT OR REPLACE`.
  Future<void> guardar(Ruta ruta, {required String usuarioId}) {
    return _db.transaction((txn) async {
      await txn.delete(
        TablaRutaCache.tabla,
        where:
            '${TablaRutaCache.usuarioId} = ? AND '
            '${TablaRutaCache.atractivoDestinoId} = ? AND '
            '${TablaRutaCache.perfil} = ?',
        whereArgs: [usuarioId, ruta.atractivoDestinoId, enumASql(ruta.perfil)],
      );
      await txn.insert(
        TablaRutaCache.tabla,
        RutaModel.aMap(ruta, usuarioId: usuarioId),
      );
    });
  }

  Future<Ruta?> obtenerUltima({
    required String usuarioId,
    required String atractivoId,
    required PerfilRuta perfil,
  }) async {
    final filas = await _db.rawQuery(
      'SELECT r.*, a.${TablaAtractivo.latitud} AS destino_latitud, '
      'a.${TablaAtractivo.longitud} AS destino_longitud '
      'FROM ${TablaRutaCache.tabla} r '
      'JOIN ${TablaAtractivo.tabla} a '
      'ON a.${TablaAtractivo.id} = r.${TablaRutaCache.atractivoDestinoId} '
      'WHERE r.${TablaRutaCache.usuarioId} = ? '
      'AND r.${TablaRutaCache.atractivoDestinoId} = ? '
      'AND r.${TablaRutaCache.perfil} = ?',
      [usuarioId, atractivoId, enumASql(perfil)],
    );
    if (filas.isEmpty) return null;
    final fila = filas.first;
    return RutaModel.deMap(
      fila,
      destino: Coordenada(
        latitud: fila.real('destino_latitud'),
        longitud: fila.real('destino_longitud'),
      ),
    );
  }
}
