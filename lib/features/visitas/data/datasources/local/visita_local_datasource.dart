import 'dart:convert';

import 'package:smart_tourism_ar/core/data/bd/ejecucion_local.dart';
import 'package:smart_tourism_ar/core/data/bd/fechas_sqlite.dart';
import 'package:smart_tourism_ar/core/data/bd/paginacion_sql.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/core/data/cola/cola_sincronizacion_local_datasource.dart';
import 'package:smart_tourism_ar/core/data/cola/entrada_cola_model.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/pagina.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/tipo_entidad_sync.dart';
import 'package:smart_tourism_ar/features/visitas/data/models/visita_model.dart';
import 'package:smart_tourism_ar/features/visitas/domain/entities/visita.dart';
import 'package:sqflite/sqflite.dart';

/// Inserción condicional: ni el mismo id ni otra visita del mismo atractivo
/// dentro de la ventana. Una sola sentencia atómica (plan 5.2).
const String _sqlInsertarSiNoHayPrevia =
    'INSERT INTO ${TablaVisita.tabla} ('
    '${TablaVisita.id}, ${TablaVisita.usuarioId}, ${TablaVisita.atractivoId}, '
    '${TablaVisita.fechaUtc}, ${TablaVisita.origen}, '
    '${TablaVisita.reconocimientoId}) '
    'SELECT ?, ?, ?, ?, ?, ? '
    'WHERE NOT EXISTS (SELECT 1 FROM ${TablaVisita.tabla} '
    'WHERE ${TablaVisita.id} = ?) '
    'AND NOT EXISTS (SELECT 1 FROM ${TablaVisita.tabla} '
    'WHERE ${TablaVisita.usuarioId} = ? AND ${TablaVisita.atractivoId} = ? '
    'AND ${TablaVisita.fechaUtc} >= ?)';

/// Visitas locales con escritura local primero y cola de sincronización.
final class VisitaLocalDataSource {
  const VisitaLocalDataSource(this._db, this._cola);

  final Database _db;
  final ColaSincronizacionLocalDataSource _cola;

  /// Inserta la visita y la encola en una misma transacción corta, solo si no
  /// hay otra del atractivo con `fechaUtc >= ventanaDesdeUtc` ni el mismo id.
  /// Devuelve `false` si no insertó.
  Future<bool> registrar(
    Visita visita, {
    required DateTime ventanaDesdeUtc,
  }) async {
    final insertada = await _db.transaction((txn) async {
      await txn.execute(_sqlInsertarSiNoHayPrevia, [
        ..._valoresInsercion(visita),
        visita.id,
        visita.usuarioId,
        visita.atractivoId,
        fechaASql(ventanaDesdeUtc),
      ]);
      if (await filasAfectadas(txn) == 0) return false;
      await _cola.reemplazarEn(txn, _entradaCrear(visita));
      return true;
    });
    if (insertada) _cola.avisarEscritura();
    return insertada;
  }

  Future<Visita?> obtenerUltima({
    required String usuarioId,
    required String atractivoId,
  }) async {
    final filas = await _db.query(
      TablaVisita.tabla,
      where: '${TablaVisita.usuarioId} = ? AND ${TablaVisita.atractivoId} = ?',
      whereArgs: [usuarioId, atractivoId],
      orderBy: '${TablaVisita.fechaUtc} DESC',
      limit: 1,
    );
    return filas.isEmpty ? null : VisitaModel.deMap(filas.first);
  }

  Future<Pagina<Visita>> listar({
    required String usuarioId,
    String? cursor,
    int limite = 20,
  }) async {
    final tamano = normalizarLimite(limite);
    final posicion = cursor == null ? null : decodificarCursor(cursor);
    final filas = await _db.query(
      TablaVisita.tabla,
      where: [
        '${TablaVisita.usuarioId} = ?',
        if (posicion != null)
          condicionDespuesDeCursor(TablaVisita.fechaUtc, TablaVisita.id),
      ].join(' AND '),
      whereArgs: [
        usuarioId,
        if (posicion != null) ...argumentosCursor(posicion),
      ],
      orderBy: '${TablaVisita.fechaUtc} DESC, ${TablaVisita.id} DESC',
      limit: tamano + 1,
    );
    return armarPagina(
      filas.map(VisitaModel.deMap).toList(),
      tamano,
      (v) => codificarCursor(fechaASql(v.fechaUtc), v.id),
    );
  }

  /// Borra la visita del usuario y encola el borrado remoto. Idempotente.
  Future<void> eliminar({
    required String usuarioId,
    required String visitaId,
    required DateTime ahoraUtc,
  }) async {
    final borrada = await _db.transaction((txn) async {
      final filas = await txn.delete(
        TablaVisita.tabla,
        where: '${TablaVisita.id} = ? AND ${TablaVisita.usuarioId} = ?',
        whereArgs: [visitaId, usuarioId],
      );
      if (filas == 0) return false;
      await _cola.reemplazarEn(
        txn,
        EntradaColaModel(
          usuarioId: usuarioId,
          entidad: TipoEntidadSync.visita,
          entidadId: visitaId,
          operacion: OperacionSync.eliminar,
          payload: jsonEncode({'usuarioId': usuarioId}),
          proximoIntentoUtc: ahoraUtc,
          fechaCreacionUtc: ahoraUtc,
        ),
      );
      return true;
    });
    if (borrada) _cola.avisarEscritura();
  }

  List<Object?> _valoresInsercion(Visita v) {
    final fila = VisitaModel.aMap(v);
    return [
      fila[TablaVisita.id],
      fila[TablaVisita.usuarioId],
      fila[TablaVisita.atractivoId],
      fila[TablaVisita.fechaUtc],
      fila[TablaVisita.origen],
      fila[TablaVisita.reconocimientoId],
    ];
  }

  EntradaColaModel _entradaCrear(Visita v) {
    return EntradaColaModel(
      usuarioId: v.usuarioId,
      entidad: TipoEntidadSync.visita,
      entidadId: v.id,
      operacion: OperacionSync.crear,
      payload: jsonEncode(VisitaModel.aJson(v)),
      proximoIntentoUtc: v.fechaUtc,
      fechaCreacionUtc: v.fechaUtc,
    );
  }
}
