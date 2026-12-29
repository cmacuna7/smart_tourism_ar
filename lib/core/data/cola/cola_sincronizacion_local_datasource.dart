import 'dart:async';

import 'package:smart_tourism_ar/core/data/bd/conversiones_sql.dart';
import 'package:smart_tourism_ar/core/data/bd/fechas_sqlite.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/core/data/cola/entrada_cola_model.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/tipo_entidad_sync.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:sqflite/sqflite.dart';

/// Antigüedad máxima de las `fallida` que se reactivan al arrancar.
const Duration kAntiguedadReactivacion = Duration(days: 7);

/// Conteos de la cola de un usuario.
typedef ConteoCola = ({int pendientes, int fallidas});

/// Cola local de operaciones pendientes (docs/03, 4.1; plan 5.2).
/// Las escrituras de otras entidades usan [reemplazarEn] dentro de su propia
/// transacción; el resto de métodos son transacciones cortas y condicionales.
final class ColaSincronizacionLocalDataSource {
  ColaSincronizacionLocalDataSource(this._db);

  final Database _db;
  final StreamController<void> _cambios = StreamController<void>.broadcast();
  final StreamController<void> _escrituras = StreamController<void>.broadcast();

  /// Avisos de escrituras locales nuevas (visita, favorito, reconocimiento):
  /// a diferencia de los cambios de la propia cola (completar, reprogramar),
  /// piden sincronizar sin crear un bucle con el sincronizador.
  Stream<void> get escrituras => _escrituras.stream;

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

  /// Payload de la operación en cola (cualquier estado) de una entidad, o
  /// `null`. Debe llamarse con el `txn` de quien escribe.
  Future<String?> payloadEn(
    DatabaseExecutor txn, {
    required String usuarioId,
    required TipoEntidadSync entidad,
    required String entidadId,
    required OperacionSync operacion,
  }) async {
    final filas = await txn.query(
      TablaCola.tabla,
      columns: [TablaCola.payload],
      where:
          '${TablaCola.usuarioId} = ? AND ${TablaCola.entidad} = ? '
          'AND ${TablaCola.entidadId} = ? AND ${TablaCola.operacion} = ?',
      whereArgs: [usuarioId, enumASql(entidad), entidadId, enumASql(operacion)],
      limit: 1,
    );
    return filas.isEmpty ? null : filas.first.texto(TablaCola.payload);
  }

  /// Avisa a los observadores; se llama tras confirmar la transacción.
  /// Tras `cerrar()` no hace nada: la escritura ya confirmada no debe fallar.
  void avisarCambio() {
    if (!_cambios.isClosed) _cambios.add(null);
  }

  /// Como [avisarCambio], y además notifica en [escrituras] que hay un dato
  /// local nuevo por enviar. Se llama tras confirmar la transacción.
  void avisarEscritura() {
    avisarCambio();
    if (!_escrituras.isClosed) _escrituras.add(null);
  }

  /// Cierra los canales de avisos (fin de la vida de la app o de una prueba).
  Future<void> cerrar() async {
    await _cambios.close();
    await _escrituras.close();
  }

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

  /// Tras un cierre inesperado: lo `en_proceso` vuelve a `pendiente`. Además
  /// acota a [ahoraUtc] los `proximo_intento_utc` posteriores a [limiteUtc]
  /// (el llamador usa `ahora + 2 x kEsperaMaxima`): un reloj que estuvo adelantado dejaría
  /// entradas esperando "en el futuro" tras volver a la hora correcta.
  Future<void> recuperarEnProceso(DateTime ahoraUtc, DateTime limiteUtc) async {
    final recuperadas = await _db.update(
      TablaCola.tabla,
      {TablaCola.estado: enumASql(EstadoCola.pendiente)},
      where: '${TablaCola.estado} = ?',
      whereArgs: [enumASql(EstadoCola.enProceso)],
    );
    final acotadas = await _db.update(
      TablaCola.tabla,
      {TablaCola.proximoIntentoUtc: fechaASql(ahoraUtc)},
      where: '${TablaCola.estado} = ? AND ${TablaCola.proximoIntentoUtc} > ?',
      whereArgs: [enumASql(EstadoCola.pendiente), fechaASql(limiteUtc)],
    );
    if (recuperadas + acotadas > 0) avisarCambio();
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
    avisarEscritura();
  }

  /// Vuelve a `pendiente` (intentos a cero) las `fallida` del usuario, creadas
  /// en los últimos [kAntiguedadReactivacion], cuyo último error fue de
  /// autorización o un timeout prolongado: un rechazo de las reglas puede dejar
  /// de serlo (una visita con fecha adelantada) y un timeout es transitorio.
  /// Se invoca una vez por arranque/usuario; si vuelve a fallar, queda `fallida`.
  /// Se identifican por el mensaje del `Failure` guardado en `ultimo_error`
  /// (un código estable exigiría migrar el esquema): si cambian esos textos,
  /// la prueba correspondiente falla.
  Future<void> reactivarFallidasRecuperables(
    String usuarioId,
    DateTime ahoraUtc,
  ) async {
    final reactivadas = await _db.update(
      TablaCola.tabla,
      {
        TablaCola.estado: enumASql(EstadoCola.pendiente),
        TablaCola.intentos: 0,
        TablaCola.proximoIntentoUtc: fechaASql(ahoraUtc),
      },
      where:
          '${TablaCola.usuarioId} = ? AND ${TablaCola.estado} = ? '
          'AND ${TablaCola.ultimoError} IN (?, ?) '
          'AND ${TablaCola.fechaCreacionUtc} >= ?',
      whereArgs: [
        usuarioId,
        enumASql(EstadoCola.fallida),
        const NoAutorizadoFailure().mensaje,
        const TiempoAgotadoFailure().mensaje,
        fechaASql(ahoraUtc.subtract(kAntiguedadReactivacion)),
      ],
    );
    if (reactivadas > 0) avisarCambio();
  }

  /// Ante un evento de red (o al volver a primer plano): adelanta a [ahoraUtc]
  /// el reintento de las `pendiente` cuyo último error fue de red o un timeout
  /// (no de cuota) y devuelve a `pendiente`, con 0 intentos, las `fallida` por
  /// timeout de menos de 7 días (no las `fallida` por autorización). Así se
  /// envían al recuperar la conexión sin esperar el backoff (RNF-08).
  Future<void> adelantarReintentosDeRed(
    String usuarioId,
    DateTime ahoraUtc,
  ) async {
    final adelantadas = await _db.update(
      TablaCola.tabla,
      {TablaCola.proximoIntentoUtc: fechaASql(ahoraUtc)},
      where:
          '${TablaCola.usuarioId} = ? AND ${TablaCola.estado} = ? '
          'AND ${TablaCola.ultimoError} IN (?, ?) '
          'AND ${TablaCola.proximoIntentoUtc} > ?',
      whereArgs: [
        usuarioId,
        enumASql(EstadoCola.pendiente),
        const SinConexionFailure().mensaje,
        const TiempoAgotadoFailure().mensaje,
        fechaASql(ahoraUtc),
      ],
    );
    final reactivadas = await _db.update(
      TablaCola.tabla,
      {
        TablaCola.estado: enumASql(EstadoCola.pendiente),
        TablaCola.intentos: 0,
        TablaCola.proximoIntentoUtc: fechaASql(ahoraUtc),
      },
      where:
          '${TablaCola.usuarioId} = ? AND ${TablaCola.estado} = ? '
          'AND ${TablaCola.ultimoError} = ? '
          'AND ${TablaCola.fechaCreacionUtc} >= ?',
      whereArgs: [
        usuarioId,
        enumASql(EstadoCola.fallida),
        const TiempoAgotadoFailure().mensaje,
        fechaASql(ahoraUtc.subtract(kAntiguedadReactivacion)),
      ],
    );
    if (adelantadas + reactivadas > 0) avisarCambio();
  }

  /// Instante del próximo reintento entre las `pendiente` y `en_proceso` del
  /// usuario (una en vuelo cuyo envío se pierde sigue necesitando el
  /// temporizador), o `null` si no hay ninguna.
  Future<DateTime?> proximoVencimiento(String usuarioId) async {
    final filas = await _db.query(
      TablaCola.tabla,
      columns: [TablaCola.proximoIntentoUtc],
      where: '${TablaCola.usuarioId} = ? AND ${TablaCola.estado} IN (?, ?)',
      whereArgs: [
        usuarioId,
        enumASql(EstadoCola.pendiente),
        enumASql(EstadoCola.enProceso),
      ],
      orderBy: '${TablaCola.proximoIntentoUtc} ASC',
      limit: 1,
    );
    return filas.isEmpty
        ? null
        : filas.first.fecha(TablaCola.proximoIntentoUtc);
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
