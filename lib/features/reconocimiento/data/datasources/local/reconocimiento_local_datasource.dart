import 'dart:convert';

import 'package:smart_tourism_ar/core/data/bd/fechas_sqlite.dart';
import 'package:smart_tourism_ar/core/data/bd/paginacion_sql.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/core/data/cola/cola_sincronizacion_local_datasource.dart';
import 'package:smart_tourism_ar/core/data/cola/entrada_cola_model.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/pagina.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/tipo_entidad_sync.dart';
import 'package:smart_tourism_ar/features/reconocimiento/data/models/reconocimiento_model.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/entities/reconocimiento.dart';
import 'package:sqflite/sqflite.dart';

/// Historial local de reconocimientos positivos (S-02).
final class ReconocimientoLocalDataSource {
  const ReconocimientoLocalDataSource(this._db, this._cola);

  final Database _db;
  final ColaSincronizacionLocalDataSource _cola;

  /// Inserta el reconocimiento y lo encola en una misma transacción corta.
  /// Idempotente por id: si ya existe no se duplica ni se vuelve a encolar.
  Future<void> registrar(Reconocimiento reconocimiento) async {
    final valores = ReconocimientoModel.aMap(reconocimiento);
    final insertado = await _db.transaction((txn) async {
      final existentes = await txn.query(
        TablaReconocimiento.tabla,
        columns: [TablaReconocimiento.id],
        where: '${TablaReconocimiento.id} = ?',
        whereArgs: [reconocimiento.id],
      );
      if (existentes.isNotEmpty) return false;
      await txn.insert(TablaReconocimiento.tabla, valores);
      await _cola.reemplazarEn(txn, _entradaDe(reconocimiento));
      return true;
    });
    if (insertado) _cola.avisarEscritura();
  }

  Future<Pagina<Reconocimiento>> listar({
    required String usuarioId,
    String? cursor,
    int limite = 20,
  }) async {
    final tamano = normalizarLimite(limite);
    final posicion = cursor == null ? null : decodificarCursor(cursor);
    final filas = await _db.query(
      TablaReconocimiento.tabla,
      where: [
        '${TablaReconocimiento.usuarioId} = ?',
        if (posicion != null)
          condicionDespuesDeCursor(
            TablaReconocimiento.fechaUtc,
            TablaReconocimiento.id,
          ),
      ].join(' AND '),
      whereArgs: [
        usuarioId,
        if (posicion != null) ...argumentosCursor(posicion),
      ],
      orderBy:
          '${TablaReconocimiento.fechaUtc} DESC, ${TablaReconocimiento.id} DESC',
      limit: tamano + 1,
    );
    return armarPagina(
      filas.map(ReconocimientoModel.deMap).toList(),
      tamano,
      (r) => codificarCursor(fechaASql(r.fechaUtc), r.id),
    );
  }

  EntradaColaModel _entradaDe(Reconocimiento r) {
    return EntradaColaModel(
      usuarioId: r.usuarioId,
      entidad: TipoEntidadSync.reconocimiento,
      entidadId: r.id,
      operacion: OperacionSync.crear,
      payload: jsonEncode(ReconocimientoModel.aJson(r)),
      proximoIntentoUtc: r.fechaUtc,
      fechaCreacionUtc: r.fechaUtc,
    );
  }
}
