import 'package:smart_tourism_ar/core/data/bd/conversiones_sql.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/core/utils/texto.dart';
import 'package:smart_tourism_ar/features/atractivos/data/datasources/local/metadatos_sync_local_datasource.dart';
import 'package:smart_tourism_ar/features/atractivos/data/models/atractivo_model.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/value_objects/filtro_catalogo.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/value_objects/resumen_refresco.dart';
import 'package:sqflite/sqflite.dart';

/// SQLite 3.9 limita a 999 las variables de una sentencia: se deja margen.
const int _maxVariablesPorConsulta = 900;

/// Efecto de aplicar un atractivo remoto sobre la caché.
enum _Efecto { nuevo, actualizado, desactivado, ignorado }

/// Caché local del catálogo (tablas `atractivo` y `atractivo_imagen`).
final class AtractivoLocalDataSource {
  const AtractivoLocalDataSource(this._db);

  final Database _db;

  Future<List<AtractivoTuristico>> obtenerCatalogo(
    FiltroCatalogo filtro,
  ) async {
    final condiciones = <String>[];
    final argumentos = <Object?>[];
    if (filtro.soloActivos) condiciones.add('${TablaAtractivo.activo} = 1');
    final categoria = filtro.categoria;
    if (categoria != null) {
      condiciones.add('${TablaAtractivo.categoria} = ?');
      argumentos.add(enumASql(categoria));
    }
    final filas = await _db.query(
      TablaAtractivo.tabla,
      where: condiciones.isEmpty ? null : condiciones.join(' AND '),
      whereArgs: argumentos.isEmpty ? null : argumentos,
      orderBy: '${TablaAtractivo.nombre} COLLATE NOCASE ASC',
    );
    return _conImagenes(_filtrarPorTexto(filas, filtro.texto));
  }

  /// El catálogo se carga completo (sin paginar por SQL), así que el texto se
  /// filtra en Dart: `LIKE` de SQLite no ignora tildes ni mayúsculas no ASCII.
  List<Map<String, Object?>> _filtrarPorTexto(
    List<Map<String, Object?>> filas,
    String? texto,
  ) {
    final buscado = plegarTexto(texto?.trim() ?? '');
    if (buscado.isEmpty) return filas;
    return [
      for (final fila in filas)
        if (plegarTexto(fila.texto(TablaAtractivo.nombre)).contains(buscado))
          fila,
    ];
  }

  Future<AtractivoTuristico?> obtenerPorId(String id) =>
      _obtenerUno(TablaAtractivo.id, id);

  Future<AtractivoTuristico?> obtenerPorEtiqueta(String etiquetaModelo) =>
      _obtenerUno(TablaAtractivo.etiquetaModelo, etiquetaModelo);

  /// Aplica un lote del servidor en una transacción corta: upsert por
  /// `version` (sin `UPSERT` ni `INSERT OR REPLACE`: SQLite 3.9 en API 24 y el
  /// `REPLACE` dispararía `CASCADE`/`RESTRICT`) y avance del cursor en la misma
  /// transacción.
  Future<ResumenRefresco> aplicarLote(
    List<AtractivoTuristico> lote, {
    required DateTime sincronizadoUtc,
    DateTime? cursorUtc,
  }) {
    return _db.transaction((txn) async {
      final efectos = <_Efecto>[];
      for (final atractivo in lote) {
        efectos.add(await _aplicarUno(txn, atractivo, sincronizadoUtc));
      }
      if (cursorUtc != null) {
        await MetadatosSyncLocalDataSource.avanzarFechaEn(
          txn,
          kClaveCursorCatalogo,
          cursorUtc,
        );
      }
      return ResumenRefresco(
        nuevos: efectos.where((e) => e == _Efecto.nuevo).length,
        actualizados: efectos.where((e) => e == _Efecto.actualizado).length,
        desactivados: efectos.where((e) => e == _Efecto.desactivado).length,
      );
    });
  }

  /// Precarga atómica: la comprobación de tabla vacía y la inserción ocurren
  /// en la misma transacción, así que no compite con un refresco remoto. Cuenta
  /// también las filas dadas de baja, para no resucitarlas. No mueve el cursor.
  /// Devuelve `null` si la tabla ya tenía filas y no se tocó nada.
  Future<ResumenRefresco?> aplicarLoteSiVacia(
    List<AtractivoTuristico> lote, {
    required DateTime sincronizadoUtc,
  }) {
    return _db.transaction((txn) async {
      final cuenta = Sqflite.firstIntValue(
        await txn.rawQuery('SELECT COUNT(*) FROM ${TablaAtractivo.tabla}'),
      );
      if ((cuenta ?? 0) > 0) return null;
      var nuevos = 0;
      for (final atractivo in lote) {
        final efecto = await _aplicarUno(txn, atractivo, sincronizadoUtc);
        if (efecto == _Efecto.nuevo) nuevos++;
      }
      return ResumenRefresco(nuevos: nuevos, actualizados: 0, desactivados: 0);
    });
  }

  Future<_Efecto> _aplicarUno(
    Transaction txn,
    AtractivoTuristico atractivo,
    DateTime sincronizadoUtc,
  ) async {
    final valores = AtractivoModel.aMap(
      atractivo,
      sincronizadoUtc: sincronizadoUtc,
    );
    final existentes = await txn.query(
      TablaAtractivo.tabla,
      columns: [
        TablaAtractivo.version,
        TablaAtractivo.fechaActualizacionUtc,
        TablaAtractivo.activo,
      ],
      where: '${TablaAtractivo.id} = ?',
      whereArgs: [atractivo.id],
    );
    if (existentes.isEmpty) {
      await _liberarEtiqueta(txn, atractivo);
      await txn.insert(TablaAtractivo.tabla, valores);
      await _reemplazarImagenes(txn, atractivo);
      return atractivo.activo ? _Efecto.nuevo : _Efecto.desactivado;
    }
    final existente = existentes.first;
    if (_esObsoleto(existente, valores)) return _Efecto.ignorado;
    await _liberarEtiqueta(txn, atractivo);
    await txn.update(
      TablaAtractivo.tabla,
      {...valores}..remove(TablaAtractivo.id),
      where: '${TablaAtractivo.id} = ?',
      whereArgs: [atractivo.id],
    );
    await _reemplazarImagenes(txn, atractivo);
    return _efectoDeActualizar(atractivo, existente);
  }

  /// Una baja de algo que ya estaba inactivo es una actualización más.
  _Efecto _efectoDeActualizar(
    AtractivoTuristico atractivo,
    Map<String, Object?> existente,
  ) {
    if (atractivo.activo) return _Efecto.actualizado;
    final estabaActivo = existente.booleano(TablaAtractivo.activo);
    return estabaActivo ? _Efecto.desactivado : _Efecto.actualizado;
  }

  /// "Gana el servidor": la etiqueta es única, así que si otro atractivo local
  /// la tenía se la quita antes de asignarla (sin esto el lote entero falla).
  Future<void> _liberarEtiqueta(
    Transaction txn,
    AtractivoTuristico atractivo,
  ) async {
    final etiqueta = atractivo.etiquetaModelo;
    if (etiqueta == null) return;
    await txn.update(
      TablaAtractivo.tabla,
      {TablaAtractivo.etiquetaModelo: null},
      where:
          '${TablaAtractivo.etiquetaModelo} = ? AND ${TablaAtractivo.id} <> ?',
      whereArgs: [etiqueta, atractivo.id],
    );
  }

  /// La versión local es posterior, o igual con la misma fecha (duplicado).
  bool _esObsoleto(Map<String, Object?> existente, Map<String, Object?> nuevo) {
    final versionLocal = existente.entero(TablaAtractivo.version);
    final versionNueva = nuevo[TablaAtractivo.version]! as int;
    if (versionLocal != versionNueva) return versionLocal > versionNueva;
    return existente[TablaAtractivo.fechaActualizacionUtc] ==
        nuevo[TablaAtractivo.fechaActualizacionUtc];
  }

  Future<void> _reemplazarImagenes(
    Transaction txn,
    AtractivoTuristico atractivo,
  ) async {
    await txn.delete(
      TablaAtractivoImagen.tabla,
      where: '${TablaAtractivoImagen.atractivoId} = ?',
      whereArgs: [atractivo.id],
    );
    for (final fila in AtractivoModel.imagenesAMaps(atractivo)) {
      await txn.insert(TablaAtractivoImagen.tabla, fila);
    }
  }

  Future<AtractivoTuristico?> _obtenerUno(String columna, String valor) async {
    final filas = await _db.query(
      TablaAtractivo.tabla,
      where: '$columna = ?',
      whereArgs: [valor],
      limit: 1,
    );
    if (filas.isEmpty) return null;
    return (await _conImagenes(filas)).first;
  }

  /// Una consulta por trozo de ids (no una por atractivo) con solo las
  /// imágenes de las filas leídas, ordenadas por atractivo y `orden`.
  Future<List<AtractivoTuristico>> _conImagenes(
    List<Map<String, Object?>> filas,
  ) async {
    if (filas.isEmpty) return [];
    final ids = [for (final fila in filas) fila.texto(TablaAtractivo.id)];
    final porAtractivo = <String, List<Map<String, Object?>>>{};
    for (var i = 0; i < ids.length; i += _maxVariablesPorConsulta) {
      final trozo = ids.skip(i).take(_maxVariablesPorConsulta).toList();
      final imagenes = await _db.query(
        TablaAtractivoImagen.tabla,
        where:
            '${TablaAtractivoImagen.atractivoId} IN '
            '(${List.filled(trozo.length, '?').join(', ')})',
        whereArgs: trozo,
        orderBy:
            '${TablaAtractivoImagen.atractivoId}, ${TablaAtractivoImagen.orden}',
      );
      for (final imagen in imagenes) {
        porAtractivo
            .putIfAbsent(
              imagen.texto(TablaAtractivoImagen.atractivoId),
              () => [],
            )
            .add(imagen);
      }
    }
    return [
      for (final fila in filas)
        AtractivoModel.deMap(
          fila,
          porAtractivo[fila.texto(TablaAtractivo.id)] ?? const [],
        ),
    ];
  }
}
