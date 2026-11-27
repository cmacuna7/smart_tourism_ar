import 'dart:async';

import 'package:smart_tourism_ar/core/data/bd/conversiones_sql.dart';
import 'package:smart_tourism_ar/core/data/bd/fechas_sqlite.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/core/data/cola/entrada_cola_model.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/tipo_entidad_sync.dart';
import 'package:sqflite/sqflite.dart';

/// Conteos de la cola de un usuario.
typedef ConteoCola = ({int pendientes, int fallidas});

/// Cola local de operaciones pendientes (docs/03, 4.1; plan 5.2).
/// Las escrituras de otras entidades usan [reemplazarEn] dentro de su propia
/// transacción; el resto de métodos son transacciones cortas y condicionales.
final class ColaSincronizacionLocalDataSource {
  ColaSincronizacionLocalDataSource(this._db);

  final Database _db;
  final StreamController<void> _cambios = StreamController<void>.broadcast();

  /// Sustituye la operación vigente de la entidad: `DELETE` de la anterior e
  /// `INSERT` nueva (id nuevo). Debe llamarse con el `txn` de quien escribe.
  Future<void> reemplazarEn(
    DatabaseExecutor txn,
    EntradaColaModel entrada,
  ) async {
    await txn.delete(
      TablaCola.tabla,
      where:
          '${TablaCola.usuarioId} = ? AND ${TablaCola.entidad} = ? '
          'AND ${TablaCola.entidadId} = ?',
      whereArgs: [
        entrada.usuarioId,
        enumASql(entrada.entidad),
        entrada.entidadId,
      ],
    );
    await txn.insert(TablaCola.tabla, entrada.aMap());
  }

  /// Avisa a los observadores; se llama tras confirmar la transacción.
  /// Tras `cerrar()` no hace nada: la escritura ya confirmada no debe fallar.
  void avisarCambio() {
    if (!_cambios.isClosed) _cambios.add(null);
  }

  /// Cierra el canal de avisos (fin de la vida de la app o de una prueba).
  Future<void> cerrar() => _cambios.close();

  /// Reclama la siguiente operación vencida, en orden de creación, con una
  /// actualización condicional (`pendiente` a `en_proceso`).
  Future<EntradaColaModel?> reclamarSiguiente(
    String usuarioId,
    DateTime ahoraUtc,
  ) {
    return _db.transaction((txn) async {
      final filas = await txn.query(
        TablaCola.tabla,
        where:
            '${TablaCola.usuarioId} = ? AND ${TablaCola.estado} = ? '
            'AND ${TablaCola.proximoIntentoUtc} <= ?',
        whereArgs: [
          usuarioId,
          enumASql(EstadoCola.pendiente),
          fechaASql(ahoraUtc),
        ],
        orderBy: '${TablaCola.id} ASC',
        limit: 1,
      );
      if (filas.isEmpty) return null;
      final entrada = EntradaColaModel.deMap(filas.first);
      final reclamada = await txn.update(
        TablaCola.tabla,
        {TablaCola.estado: enumASql(EstadoCola.enProceso)},
        where: '${TablaCola.id} = ? AND ${TablaCola.estado} = ?',
        whereArgs: [entrada.id, enumASql(EstadoCola.pendiente)],
      );
      return reclamada == 1 ? entrada : null;
    });
  }

  /// Borra la entrada solo si sigue `en_proceso` (no una sustituida).
  Future<bool> completar(int id) async {
    final borradas = await _db.delete(
      TablaCola.tabla,
      where: '${TablaCola.id} = ? AND ${TablaCola.estado} = ?',
      whereArgs: [id, enumASql(EstadoCola.enProceso)],
    );
    if (borradas > 0) avisarCambio();
    return borradas > 0;
  }

  /// Devuelve la entrada a `pendiente` con su nuevo intento y espera.
  Future<void> reprogramar(
    int id, {
    required int intentos,
    required DateTime proximoIntentoUtc,
    required String error,
  }) => _actualizarSiEnProceso(id, {
    TablaCola.estado: enumASql(EstadoCola.pendiente),
    TablaCola.intentos: intentos,
    TablaCola.proximoIntentoUtc: fechaASql(proximoIntentoUtc),
    TablaCola.ultimoError: error,
  });

  /// Pasa la entrada a `fallida`; no se reintenta sola.
  Future<void> marcarFallida(
    int id, {
    required int intentos,
    required String error,
  }) => _actualizarSiEnProceso(id, {
    TablaCola.estado: enumASql(EstadoCola.fallida),
    TablaCola.intentos: intentos,
    TablaCola.ultimoError: error,
  });

  /// Tras un cierre inesperado: lo `en_proceso` vuelve a `pendiente`.
  Future<void> recuperarEnProceso() async {
    final recuperadas = await _db.update(
      TablaCola.tabla,
      {TablaCola.estado: enumASql(EstadoCola.pendiente)},
      where: '${TablaCola.estado} = ?',
      whereArgs: [enumASql(EstadoCola.enProceso)],
    );
    if (recuperadas > 0) avisarCambio();
  }

  /// Devuelve a la cola las fallidas del usuario, con intentos a cero.
  Future<void> reintentarFallidas(String usuarioId, DateTime ahoraUtc) async {
    await _db.update(
      TablaCola.tabla,
      {
        TablaCola.estado: enumASql(EstadoCola.pendiente),
        TablaCola.intentos: 0,
        TablaCola.proximoIntentoUtc: fechaASql(ahoraUtc),
      },
      where: '${TablaCola.usuarioId} = ? AND ${TablaCola.estado} = ?',
      whereArgs: [usuarioId, enumASql(EstadoCola.fallida)],
    );
    avisarCambio();
  }

  Future<ConteoCola> contar(String usuarioId) async {
    final filas = await _db.rawQuery(
      'SELECT ${TablaCola.estado} AS estado, COUNT(*) AS total '
      'FROM ${TablaCola.tabla} WHERE ${TablaCola.usuarioId} = ? '
      'GROUP BY ${TablaCola.estado}',
      [usuarioId],
    );
    var fallidas = 0;
    var pendientes = 0;
    for (final fila in filas) {
      final total = fila.entero('total');
      if (fila.texto('estado') == enumASql(EstadoCola.fallida)) {
        fallidas += total;
      } else {
        pendientes += total;
      }
    }
    return (pendientes: pendientes, fallidas: fallidas);
  }

  /// Ids de las operaciones en cola (cualquier estado) de una entidad.
  Future<Set<String>> idsPorEntidad(
    String usuarioId,
    TipoEntidadSync entidad,
  ) async {
    final filas = await _db.query(
      TablaCola.tabla,
      columns: [TablaCola.entidadId],
      where: '${TablaCola.usuarioId} = ? AND ${TablaCola.entidad} = ?',
      whereArgs: [usuarioId, enumASql(entidad)],
    );
    return {for (final fila in filas) fila.texto(TablaCola.entidadId)};
  }

  /// Emite el total en cola (cualquier estado) ahora y tras cada cambio.
  Stream<int> observarTotal(String usuarioId) {
    final controlador = StreamController<int>();
    StreamSubscription<void>? suscripcion;
    Future<void> emitir() async {
      try {
        final conteo = await contar(usuarioId);
        if (!controlador.isClosed) {
          controlador.add(conteo.pendientes + conteo.fallidas);
        }
      } on Object catch (error) {
        if (!controlador.isClosed) controlador.addError(error);
      }
    }

    controlador
      ..onListen = () {
        suscripcion = _cambios.stream.listen((_) => unawaited(emitir()));
        unawaited(emitir());
      }
      ..onCancel = () async {
        await suscripcion?.cancel();
        await controlador.close();
      };
    return controlador.stream;
  }

  Future<void> _actualizarSiEnProceso(
    int id,
    Map<String, Object?> valores,
  ) async {
    await _db.update(
      TablaCola.tabla,
      valores,
      where: '${TablaCola.id} = ? AND ${TablaCola.estado} = ?',
      whereArgs: [id, enumASql(EstadoCola.enProceso)],
    );
    avisarCambio();
  }
}
