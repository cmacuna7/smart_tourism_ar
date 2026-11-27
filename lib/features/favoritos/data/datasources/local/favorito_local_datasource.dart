import 'dart:convert';

import 'package:smart_tourism_ar/core/data/bd/ejecucion_local.dart';
import 'package:smart_tourism_ar/core/data/bd/fechas_sqlite.dart';
import 'package:smart_tourism_ar/core/data/bd/paginacion_sql.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/core/data/cola/cola_sincronizacion_local_datasource.dart';
import 'package:smart_tourism_ar/core/data/cola/entrada_cola_model.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/pagina.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/tipo_entidad_sync.dart';
import 'package:smart_tourism_ar/features/favoritos/data/models/favorito_model.dart';
import 'package:smart_tourism_ar/features/favoritos/domain/entities/favorito.dart';
import 'package:sqflite/sqflite.dart';

/// Inserción idempotente por clave primaria `(usuario_id, atractivo_id)`.
/// Se evita `INSERT OR IGNORE`: también ignoraría errores de `CHECK`.
const String _sqlInsertarSiNoExiste =
    'INSERT INTO ${TablaFavorito.tabla} ('
    '${TablaFavorito.usuarioId}, ${TablaFavorito.atractivoId}, '
    '${TablaFavorito.fechaUtc}) '
    'SELECT ?, ?, ? WHERE NOT EXISTS (SELECT 1 FROM ${TablaFavorito.tabla} '
    'WHERE ${TablaFavorito.usuarioId} = ? AND ${TablaFavorito.atractivoId} = ?)';

/// Favoritos locales con escritura local primero y cola de sincronización.
final class FavoritoLocalDataSource {
  const FavoritoLocalDataSource(this._db, this._cola);

  final Database _db;
  final ColaSincronizacionLocalDataSource _cola;

  /// Marca el favorito y encola `crear`; si ya existía no hace nada.
  Future<void> marcar(Favorito favorito) async {
    final cambiado = await _db.transaction((txn) async {
      await txn.execute(_sqlInsertarSiNoExiste, [
        favorito.usuarioId,
        favorito.atractivoId,
        fechaASql(favorito.fechaUtc),
        favorito.usuarioId,
        favorito.atractivoId,
      ]);
      if (await filasAfectadas(txn) == 0) return false;
      await _cola.reemplazarEn(txn, _entrada(favorito, OperacionSync.crear));
      return true;
    });
    if (cambiado) _cola.avisarCambio();
  }

  /// Quita el favorito y encola `eliminar`; si no existía no hace nada.
  /// La fecha de la baja nunca queda por detrás de la marca previa (+1 ms):
  /// si el reloj retrocede, el servidor aún ordena la baja después del alta.
  Future<void> desmarcar({
    required String usuarioId,
    required String atractivoId,
    required DateTime fechaUtc,
  }) async {
    final cambiado = await _db.transaction((txn) async {
      final previo = await txn.query(
        TablaFavorito.tabla,
        where:
            '${TablaFavorito.usuarioId} = ? AND ${TablaFavorito.atractivoId} = ?',
        whereArgs: [usuarioId, atractivoId],
      );
      if (previo.isEmpty) return false;
      final fechaBaja = _noAnterior(
        fechaUtc,
        FavoritoModel.deMap(previo.first).fechaUtc,
      );
      await txn.delete(
        TablaFavorito.tabla,
        where:
            '${TablaFavorito.usuarioId} = ? AND ${TablaFavorito.atractivoId} = ?',
        whereArgs: [usuarioId, atractivoId],
      );
      final favorito = Favorito(
        usuarioId: usuarioId,
        atractivoId: atractivoId,
        fechaUtc: fechaBaja,
      );
      await _cola.reemplazarEn(
        txn,
        _entrada(favorito, OperacionSync.eliminar, vencimiento: fechaUtc),
      );
      return true;
    });
    if (cambiado) _cola.avisarCambio();
  }

  /// `max(ahora, marca + 1 ms)`.
  DateTime _noAnterior(DateTime ahora, DateTime marca) {
    final minima = marca.add(const Duration(milliseconds: 1));
    return ahora.isBefore(minima) ? minima : ahora;
  }

  Future<bool> esFavorito({
    required String usuarioId,
    required String atractivoId,
  }) async {
    final filas = await _db.query(
      TablaFavorito.tabla,
      columns: [TablaFavorito.atractivoId],
      where:
          '${TablaFavorito.usuarioId} = ? AND ${TablaFavorito.atractivoId} = ?',
      whereArgs: [usuarioId, atractivoId],
    );
    return filas.isNotEmpty;
  }

  Future<Pagina<Favorito>> listar({
    required String usuarioId,
    String? cursor,
    int limite = 50,
  }) async {
    final tamano = normalizarLimite(limite);
    final posicion = cursor == null ? null : decodificarCursor(cursor);
    final filas = await _db.query(
      TablaFavorito.tabla,
      where: [
        '${TablaFavorito.usuarioId} = ?',
        if (posicion != null)
          condicionDespuesDeCursor(
            TablaFavorito.fechaUtc,
            TablaFavorito.atractivoId,
          ),
      ].join(' AND '),
      whereArgs: [
        usuarioId,
        if (posicion != null) ...argumentosCursor(posicion),
      ],
      orderBy:
          '${TablaFavorito.fechaUtc} DESC, ${TablaFavorito.atractivoId} DESC',
      limit: tamano + 1,
    );
    return armarPagina(
      filas.map(FavoritoModel.deMap).toList(),
      tamano,
      (f) => codificarCursor(fechaASql(f.fechaUtc), f.atractivoId),
    );
  }

  EntradaColaModel _entrada(
    Favorito favorito,
    OperacionSync operacion, {
    DateTime? vencimiento,
  }) {
    return EntradaColaModel(
      usuarioId: favorito.usuarioId,
      entidad: TipoEntidadSync.favorito,
      entidadId: favorito.atractivoId,
      operacion: operacion,
      payload: jsonEncode(FavoritoModel.aJson(favorito)),
      // La baja puede llevar una fecha posterior al reloj (ver `desmarcar`),
      // pero debe poder enviarse ya.
      proximoIntentoUtc: vencimiento ?? favorito.fechaUtc,
      fechaCreacionUtc: favorito.fechaUtc,
    );
  }
}
