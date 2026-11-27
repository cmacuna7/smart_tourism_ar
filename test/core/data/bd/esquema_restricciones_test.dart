// TC-119 (RNF-19): cada CHECK, NOT NULL y clave foránea del DDL de docs/03,
// sección 4.1, rechaza un valor inválido y acepta los valores límite; y los
// índices de la sección 4.2 son los que usan las consultas reales.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:sqflite/sqflite.dart';

import '../../../fakes/bd_prueba.dart';

const _z = '2026-11-26T12:00:00.000Z';

typedef _Fila = Map<String, Object?>;

/// Filas válidas mínimas por tabla. Los ids (`u9`, `a9`, `r9`...) no chocan con
/// las filas base del `setUp` (`u1`, `a1`, `r1`).
final Map<String, _Fila Function()> _validas = {
  TablaUsuario.tabla: () => {
    TablaUsuario.id: 'u9',
    TablaUsuario.nombre: 'Ana',
    TablaUsuario.rol: 'turista',
    TablaUsuario.fechaCreacionUtc: _z,
  },
  TablaAtractivo.tabla: () => {
    TablaAtractivo.id: 'a9',
    TablaAtractivo.nombre: 'Nombre',
    TablaAtractivo.descripcionHistorica: 'Historia',
    TablaAtractivo.categoria: 'monumento',
    TablaAtractivo.latitud: -0.2,
    TablaAtractivo.longitud: -78.5,
    TablaAtractivo.version: 1,
    TablaAtractivo.fechaActualizacionUtc: _z,
    TablaAtractivo.fechaSincronizacionUtc: _z,
  },
  TablaAtractivoImagen.tabla: () => {
    TablaAtractivoImagen.atractivoId: 'a1',
    TablaAtractivoImagen.orden: 5,
    TablaAtractivoImagen.rutaAsset: 'assets/x.jpg',
  },
  TablaReconocimiento.tabla: () => {
    TablaReconocimiento.id: 'r9',
    TablaReconocimiento.usuarioId: 'u1',
    TablaReconocimiento.atractivoId: 'a1',
    TablaReconocimiento.etiqueta: 'et',
    TablaReconocimiento.confianza: 0.9,
    TablaReconocimiento.umbralAplicado: 0.8,
    TablaReconocimiento.versionModelo: '1.0.0',
    TablaReconocimiento.fechaUtc: _z,
  },
  TablaVisita.tabla: () => {
    TablaVisita.id: 'v9',
    TablaVisita.usuarioId: 'u1',
    TablaVisita.atractivoId: 'a1',
    TablaVisita.fechaUtc: _z,
    TablaVisita.origen: 'manual',
  },
  TablaFavorito.tabla: () => {
    TablaFavorito.usuarioId: 'u1',
    TablaFavorito.atractivoId: 'a1',
    TablaFavorito.fechaUtc: _z,
  },
  TablaRutaCache.tabla: () => {
    TablaRutaCache.id: 'ruta9',
    TablaRutaCache.usuarioId: 'u1',
    TablaRutaCache.atractivoDestinoId: 'a1',
    TablaRutaCache.perfil: 'a_pie',
    TablaRutaCache.origenLatitud: -0.2,
    TablaRutaCache.origenLongitud: -78.5,
    TablaRutaCache.distanciaMetros: 10,
    TablaRutaCache.duracionSegundos: 10,
    TablaRutaCache.geometria: '[]',
    TablaRutaCache.fechaCalculoUtc: _z,
  },
  TablaCola.tabla: () => {
    TablaCola.usuarioId: 'u1',
    TablaCola.entidad: 'visita',
    TablaCola.entidadId: 'v9',
    TablaCola.operacion: 'crear',
    TablaCola.payload: '{}',
    TablaCola.proximoIntentoUtc: _z,
    TablaCola.fechaCreacionUtc: _z,
  },
  TablaMetadatosSync.tabla: () => {
    TablaMetadatosSync.clave: 'k',
    TablaMetadatosSync.valor: 'v',
  },
};

/// Caso de restricción: la fila válida con una columna cambiada.
typedef _Caso = ({String tabla, String columna, Object? valor});

_Caso _c(String tabla, String columna, Object? valor) =>
    (tabla: tabla, columna: columna, valor: valor);

String _texto(int longitud) => 'a' * longitud;

String _titulo(_Caso caso) {
  final valor = caso.valor.toString();
  final corto = valor.length > 20 ? '<${valor.length} caracteres>' : valor;
  return '${caso.tabla}.${caso.columna} = $corto';
}

final List<_Caso> _invalidos = [
  // ids NULL (SQLite permite NULL en `TEXT PRIMARY KEY` sin NOT NULL)
  _c(TablaUsuario.tabla, TablaUsuario.id, null),
  _c(TablaAtractivo.tabla, TablaAtractivo.id, null),
  _c(TablaReconocimiento.tabla, TablaReconocimiento.id, null),
  _c(TablaVisita.tabla, TablaVisita.id, null),
  _c(TablaRutaCache.tabla, TablaRutaCache.id, null),
  _c(TablaMetadatosSync.tabla, TablaMetadatosSync.clave, null),
  // fechas con formato estricto (minúscula, sin milisegundos, sufijo extra)
  _c(
    TablaUsuario.tabla,
    TablaUsuario.fechaCreacionUtc,
    '2026-11-26T12:00:00.000z',
  ),
  _c(TablaUsuario.tabla, TablaUsuario.fechaCreacionUtc, '2026-11-26T12:00:00Z'),
  _c(TablaUsuario.tabla, TablaUsuario.fechaCreacionUtc, 'basura.000Z'),
  _c(
    TablaAtractivo.tabla,
    TablaAtractivo.fechaActualizacionUtc,
    '2026-11-26T12:00:00Z',
  ),
  _c(
    TablaAtractivo.tabla,
    TablaAtractivo.fechaSincronizacionUtc,
    '2026-11-26T12:00:00.000Zx',
  ),
  _c(
    TablaReconocimiento.tabla,
    TablaReconocimiento.fechaUtc,
    '2026-11-26T12:00:00Z',
  ),
  _c(TablaVisita.tabla, TablaVisita.fechaUtc, '2026-11-26T12:00:00.000z'),
  _c(TablaFavorito.tabla, TablaFavorito.fechaUtc, '2026-11-26T12:00:00Z'),
  _c(
    TablaRutaCache.tabla,
    TablaRutaCache.fechaCalculoUtc,
    '2026-11-26T12:00:00Z',
  ),
  _c(TablaCola.tabla, TablaCola.proximoIntentoUtc, '2026-11-26T12:00:00.000z'),
  _c(TablaCola.tabla, TablaCola.fechaCreacionUtc, '2026-11-26T12:00:00Z'),
  // url: GLOB distingue mayúsculas y exige algo tras el esquema
  _c(
    TablaAtractivoImagen.tabla,
    TablaAtractivoImagen.url,
    'HTTPS://x.ec/a.jpg',
  ),
  _c(TablaAtractivoImagen.tabla, TablaAtractivoImagen.url, 'https://'),
  // usuario
  _c(TablaUsuario.tabla, TablaUsuario.nombre, ''),
  _c(TablaUsuario.tabla, TablaUsuario.nombre, _texto(81)),
  _c(TablaUsuario.tabla, TablaUsuario.nombre, null),
  _c(TablaUsuario.tabla, TablaUsuario.rol, 'superadmin'),
  _c(TablaUsuario.tabla, TablaUsuario.rol, 'Turista'),
  _c(TablaUsuario.tabla, TablaUsuario.fechaCreacionUtc, '2026-11-26T12:00:00'),
  _c(TablaUsuario.tabla, TablaUsuario.fechaCreacionUtc, null),
  // atractivo
  _c(TablaAtractivo.tabla, TablaAtractivo.nombre, ''),
  _c(TablaAtractivo.tabla, TablaAtractivo.nombre, _texto(121)),
  _c(TablaAtractivo.tabla, TablaAtractivo.descripcionHistorica, null),
  _c(TablaAtractivo.tabla, TablaAtractivo.categoria, 'playa'),
  _c(TablaAtractivo.tabla, TablaAtractivo.categoria, 'sitioHistorico'),
  _c(TablaAtractivo.tabla, TablaAtractivo.latitud, 90.0001),
  _c(TablaAtractivo.tabla, TablaAtractivo.latitud, -90.0001),
  _c(TablaAtractivo.tabla, TablaAtractivo.latitud, null),
  _c(TablaAtractivo.tabla, TablaAtractivo.longitud, 180.0001),
  _c(TablaAtractivo.tabla, TablaAtractivo.longitud, -180.0001),
  _c(TablaAtractivo.tabla, TablaAtractivo.longitud, null),
  _c(TablaAtractivo.tabla, TablaAtractivo.activo, 2),
  _c(TablaAtractivo.tabla, TablaAtractivo.activo, -1),
  _c(TablaAtractivo.tabla, TablaAtractivo.version, 0),
  _c(TablaAtractivo.tabla, TablaAtractivo.version, -3),
  _c(TablaAtractivo.tabla, TablaAtractivo.fechaActualizacionUtc, '2026-01-01'),
  _c(TablaAtractivo.tabla, TablaAtractivo.fechaSincronizacionUtc, '2026-01-01'),
  // atractivo_imagen
  _c(TablaAtractivoImagen.tabla, TablaAtractivoImagen.orden, -1),
  _c(TablaAtractivoImagen.tabla, TablaAtractivoImagen.orden, null),
  _c(TablaAtractivoImagen.tabla, TablaAtractivoImagen.atractivoId, 'fantasma'),
  _c(TablaAtractivoImagen.tabla, TablaAtractivoImagen.atractivoId, null),
  _c(TablaAtractivoImagen.tabla, TablaAtractivoImagen.url, 'http://x.ec/a.jpg'),
  _c(TablaAtractivoImagen.tabla, TablaAtractivoImagen.url, 'ftp://x.ec/a.jpg'),
  _c(TablaAtractivoImagen.tabla, TablaAtractivoImagen.url, 'x.ec/a.jpg'),
  _c(TablaAtractivoImagen.tabla, TablaAtractivoImagen.rutaAsset, null),
  // reconocimiento
  _c(TablaReconocimiento.tabla, TablaReconocimiento.confianza, -0.01),
  _c(TablaReconocimiento.tabla, TablaReconocimiento.confianza, 1.01),
  _c(TablaReconocimiento.tabla, TablaReconocimiento.confianza, null),
  _c(TablaReconocimiento.tabla, TablaReconocimiento.umbralAplicado, -0.01),
  _c(TablaReconocimiento.tabla, TablaReconocimiento.umbralAplicado, 1.01),
  _c(TablaReconocimiento.tabla, TablaReconocimiento.etiqueta, null),
  _c(TablaReconocimiento.tabla, TablaReconocimiento.versionModelo, null),
  _c(TablaReconocimiento.tabla, TablaReconocimiento.fechaUtc, '2026-11-26'),
  _c(TablaReconocimiento.tabla, TablaReconocimiento.usuarioId, 'fantasma'),
  _c(TablaReconocimiento.tabla, TablaReconocimiento.atractivoId, 'fantasma'),
  // visita
  _c(TablaVisita.tabla, TablaVisita.fechaUtc, '2026-11-26T12:00:00+00:00'),
  _c(TablaVisita.tabla, TablaVisita.origen, 'gps'),
  _c(TablaVisita.tabla, TablaVisita.origen, null),
  _c(TablaVisita.tabla, TablaVisita.usuarioId, 'fantasma'),
  _c(TablaVisita.tabla, TablaVisita.atractivoId, 'fantasma'),
  _c(TablaVisita.tabla, TablaVisita.reconocimientoId, 'fantasma'),
  // favorito
  _c(TablaFavorito.tabla, TablaFavorito.fechaUtc, '2026-11-26T12:00:00'),
  _c(TablaFavorito.tabla, TablaFavorito.usuarioId, 'fantasma'),
  _c(TablaFavorito.tabla, TablaFavorito.atractivoId, 'fantasma'),
  // ruta_cache
  _c(TablaRutaCache.tabla, TablaRutaCache.perfil, 'bicicleta'),
  _c(TablaRutaCache.tabla, TablaRutaCache.origenLatitud, 91),
  _c(TablaRutaCache.tabla, TablaRutaCache.origenLatitud, -91),
  _c(TablaRutaCache.tabla, TablaRutaCache.origenLongitud, 181),
  _c(TablaRutaCache.tabla, TablaRutaCache.origenLongitud, -181),
  _c(TablaRutaCache.tabla, TablaRutaCache.distanciaMetros, -1),
  _c(TablaRutaCache.tabla, TablaRutaCache.duracionSegundos, -1),
  _c(TablaRutaCache.tabla, TablaRutaCache.geometria, null),
  _c(TablaRutaCache.tabla, TablaRutaCache.fechaCalculoUtc, '2026-11-26'),
  _c(TablaRutaCache.tabla, TablaRutaCache.usuarioId, 'fantasma'),
  _c(TablaRutaCache.tabla, TablaRutaCache.atractivoDestinoId, 'fantasma'),
  // cola_sincronizacion
  _c(TablaCola.tabla, TablaCola.entidad, 'ruta'),
  _c(TablaCola.tabla, TablaCola.operacion, 'actualizar'),
  _c(TablaCola.tabla, TablaCola.estado, 'completada'),
  _c(TablaCola.tabla, TablaCola.intentos, -1),
  _c(TablaCola.tabla, TablaCola.payload, null),
  _c(TablaCola.tabla, TablaCola.entidadId, null),
  _c(TablaCola.tabla, TablaCola.proximoIntentoUtc, '2026-11-26T12:00:00'),
  _c(TablaCola.tabla, TablaCola.fechaCreacionUtc, '2026-11-26T12:00:00'),
  _c(TablaCola.tabla, TablaCola.usuarioId, 'fantasma'),
  // metadatos_sync
  _c(TablaMetadatosSync.tabla, TablaMetadatosSync.valor, null),
];

/// Valores límite que SÍ deben aceptarse.
final List<_Caso> _limitesValidos = [
  _c(
    TablaUsuario.tabla,
    TablaUsuario.fechaCreacionUtc,
    '2026-01-02T03:04:05.006Z',
  ),
  _c(TablaCola.tabla, TablaCola.proximoIntentoUtc, '2026-12-31T23:59:59.999Z'),
  _c(TablaUsuario.tabla, TablaUsuario.nombre, 'A'),
  _c(TablaUsuario.tabla, TablaUsuario.nombre, _texto(80)),
  _c(TablaUsuario.tabla, TablaUsuario.rol, 'administrador'),
  _c(TablaAtractivo.tabla, TablaAtractivo.nombre, _texto(1)),
  _c(TablaAtractivo.tabla, TablaAtractivo.nombre, _texto(120)),
  _c(TablaAtractivo.tabla, TablaAtractivo.latitud, 90),
  _c(TablaAtractivo.tabla, TablaAtractivo.latitud, -90),
  _c(TablaAtractivo.tabla, TablaAtractivo.longitud, 180),
  _c(TablaAtractivo.tabla, TablaAtractivo.longitud, -180),
  _c(TablaAtractivo.tabla, TablaAtractivo.activo, 0),
  _c(TablaAtractivo.tabla, TablaAtractivo.version, 1),
  _c(TablaAtractivo.tabla, TablaAtractivo.categoria, 'otro'),
  _c(TablaAtractivoImagen.tabla, TablaAtractivoImagen.orden, 0),
  _c(TablaAtractivoImagen.tabla, TablaAtractivoImagen.url, 'https://x.ec/a'),
  _c(TablaReconocimiento.tabla, TablaReconocimiento.confianza, 0),
  _c(TablaReconocimiento.tabla, TablaReconocimiento.confianza, 1),
  _c(TablaReconocimiento.tabla, TablaReconocimiento.umbralAplicado, 0),
  _c(TablaReconocimiento.tabla, TablaReconocimiento.umbralAplicado, 1),
  _c(TablaVisita.tabla, TablaVisita.origen, 'geolocalizacion'),
  _c(TablaVisita.tabla, TablaVisita.origen, 'reconocimiento'),
  _c(TablaVisita.tabla, TablaVisita.reconocimientoId, 'r1'),
  _c(TablaRutaCache.tabla, TablaRutaCache.origenLatitud, 90),
  _c(TablaRutaCache.tabla, TablaRutaCache.origenLatitud, -90),
  _c(TablaRutaCache.tabla, TablaRutaCache.origenLongitud, 180),
  _c(TablaRutaCache.tabla, TablaRutaCache.origenLongitud, -180),
  _c(TablaRutaCache.tabla, TablaRutaCache.distanciaMetros, 0),
  _c(TablaRutaCache.tabla, TablaRutaCache.duracionSegundos, 0),
  _c(TablaRutaCache.tabla, TablaRutaCache.perfil, 'en_coche'),
  _c(TablaCola.tabla, TablaCola.intentos, 0),
  _c(TablaCola.tabla, TablaCola.estado, 'fallida'),
  _c(TablaCola.tabla, TablaCola.estado, 'en_proceso'),
  _c(TablaCola.tabla, TablaCola.operacion, 'eliminar'),
  _c(TablaCola.tabla, TablaCola.entidad, 'favorito'),
  _c(TablaCola.tabla, TablaCola.entidad, 'reconocimiento'),
];

void main() {
  late Database db;

  Future<void> insertarValida(String tabla, [_Fila cambios = const {}]) =>
      db.insert(tabla, _validas[tabla]!()..addAll(cambios));

  Future<int> contar(String tabla) async =>
      Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM $tabla'))!;

  setUp(() async {
    db = await abrirBdPrueba();
    await insertarValida(TablaUsuario.tabla, {TablaUsuario.id: 'u1'});
    await insertarValida(TablaAtractivo.tabla, {TablaAtractivo.id: 'a1'});
    await insertarValida(TablaReconocimiento.tabla, {
      TablaReconocimiento.id: 'r1',
    });
  });

  tearDown(() => db.close());

  test('las filas base son válidas en todas las tablas', () async {
    for (final tabla in _validas.keys) {
      await insertarValida(tabla);
      expect(await contar(tabla), greaterThanOrEqualTo(1), reason: tabla);
    }
  });

  group('valores inválidos rechazados por la base', () {
    for (final caso in _invalidos) {
      test(_titulo(caso), () async {
        final antes = await contar(caso.tabla);
        await expectLater(
          insertarValida(caso.tabla, {caso.columna: caso.valor}),
          throwsA(isA<DatabaseException>()),
        );
        expect(await contar(caso.tabla), antes);
      });
    }
  });

  group('valores límite aceptados por la base', () {
    for (final caso in _limitesValidos) {
      test(_titulo(caso), () async {
        final antes = await contar(caso.tabla);
        await insertarValida(caso.tabla, {caso.columna: caso.valor});
        expect(await contar(caso.tabla), antes + 1);
      });
    }
  });

  group('ON DELETE', () {
    Future<void> sembrarDependientes() async {
      await insertarValida(TablaVisita.tabla, {
        TablaVisita.reconocimientoId: 'r1',
      });
      await insertarValida(TablaFavorito.tabla);
      await insertarValida(TablaRutaCache.tabla);
      await insertarValida(TablaCola.tabla);
      await insertarValida(TablaAtractivoImagen.tabla);
    }

    test(
      'borrar el usuario cascada a todos sus datos y deja el catálogo',
      () async {
        await sembrarDependientes();

        await db.delete(TablaUsuario.tabla, where: 'id = ?', whereArgs: ['u1']);

        for (final tabla in [
          TablaReconocimiento.tabla,
          TablaVisita.tabla,
          TablaFavorito.tabla,
          TablaRutaCache.tabla,
          TablaCola.tabla,
        ]) {
          expect(await contar(tabla), 0, reason: tabla);
        }
        expect(await contar(TablaAtractivo.tabla), 1);
        expect(await contar(TablaAtractivoImagen.tabla), 1);
      },
    );

    test('RESTRICT: reconocimiento, visita o favorito impiden borrar el '
        'atractivo', () async {
      Future<void> intentarBorrar() =>
          db.delete(TablaAtractivo.tabla, where: 'id = ?', whereArgs: ['a1']);
      // r1 (reconocimiento) ya referencia a a1.
      await expectLater(intentarBorrar(), throwsA(isA<DatabaseException>()));
      await db.delete(TablaReconocimiento.tabla);

      await insertarValida(TablaFavorito.tabla);
      await expectLater(intentarBorrar(), throwsA(isA<DatabaseException>()));
      await db.delete(TablaFavorito.tabla);

      await insertarValida(TablaVisita.tabla);
      await expectLater(intentarBorrar(), throwsA(isA<DatabaseException>()));
      expect(await contar(TablaAtractivo.tabla), 1);
    });

    test('CASCADE: borrar el atractivo sin datos de usuario limpia imágenes y '
        'rutas', () async {
      await db.delete(TablaReconocimiento.tabla);
      await insertarValida(TablaAtractivoImagen.tabla);
      await insertarValida(TablaRutaCache.tabla);

      await db.delete(TablaAtractivo.tabla, where: 'id = ?', whereArgs: ['a1']);

      expect(await contar(TablaAtractivoImagen.tabla), 0);
      expect(await contar(TablaRutaCache.tabla), 0);
    });

    test('SET NULL: borrar el reconocimiento conserva la visita', () async {
      await insertarValida(TablaVisita.tabla, {
        TablaVisita.reconocimientoId: 'r1',
      });

      await db.delete(
        TablaReconocimiento.tabla,
        where: 'id = ?',
        whereArgs: ['r1'],
      );

      final visita = (await db.query(TablaVisita.tabla)).single;
      expect(visita[TablaVisita.reconocimientoId], isNull);
    });
  });

  group('claves primarias y únicas', () {
    test(
      'una PK repetida se rechaza en cada tabla con clave natural',
      () async {
        final tablas = [
          TablaReconocimiento.tabla,
          TablaVisita.tabla,
          TablaFavorito.tabla,
          TablaRutaCache.tabla,
          TablaMetadatosSync.tabla,
          TablaUsuario.tabla,
          TablaAtractivo.tabla,
        ];
        for (final tabla in tablas) {
          await insertarValida(tabla);
          await expectLater(
            insertarValida(tabla),
            throwsA(isA<DatabaseException>()),
            reason: tabla,
          );
        }
      },
    );

    test('INSERT OR REPLACE sobre usuario dispara CASCADE: por eso la '
        'app nunca lo usa', () async {
      await insertarValida(TablaFavorito.tabla);

      await db.insert(
        TablaUsuario.tabla,
        _validas[TablaUsuario.tabla]!()..[TablaUsuario.id] = 'u1',
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      expect(await db.query(TablaFavorito.tabla), isEmpty);
    });
  });

  group('índices (docs/03, sección 4.2) usados por las consultas reales', () {
    Future<String> plan(String sql, [List<Object?> args = const []]) async {
      final filas = await db.rawQuery('EXPLAIN QUERY PLAN $sql', args);
      return filas.map((f) => f['detail']).join(' | ');
    }

    test(
      'catálogo activo ordenado por nombre, sin ordenación temporal',
      () async {
        final detalle = await plan(
          'SELECT * FROM atractivo WHERE activo = 1 '
          'ORDER BY nombre COLLATE NOCASE ASC',
        );
        expect(detalle, contains('idx_atractivo_activo_nombre'));
        expect(detalle, isNot(contains('TEMP B-TREE')));
      },
    );

    test('historial de visitas del usuario', () async {
      final detalle = await plan(
        'SELECT * FROM visita WHERE usuario_id = ? '
        'ORDER BY fecha_utc DESC, id DESC LIMIT 21',
        ['u1'],
      );
      expect(detalle, contains('idx_visita_usuario'));
    });

    test('control de duplicados de visita en la ventana', () async {
      final detalle = await plan(
        'SELECT 1 FROM visita WHERE usuario_id = ? AND atractivo_id = ? '
        'AND fecha_utc >= ?',
        ['u1', 'a1', _z],
      );
      expect(detalle, contains('idx_visita_usuario_atractivo'));
    });

    test('lista de favoritos del usuario', () async {
      final detalle = await plan(
        'SELECT * FROM favorito WHERE usuario_id = ? '
        'ORDER BY fecha_utc DESC, atractivo_id DESC LIMIT 51',
        ['u1'],
      );
      expect(detalle, contains('idx_favorito_usuario_fecha'));
    });

    test('historial de reconocimientos del usuario', () async {
      final detalle = await plan(
        'SELECT * FROM reconocimiento WHERE usuario_id = ? '
        'ORDER BY fecha_utc DESC, id DESC LIMIT 21',
        ['u1'],
      );
      expect(detalle, contains('idx_reconocimiento_usuario'));
    });

    test('siguiente operación pendiente de la cola', () async {
      final detalle = await plan(
        'SELECT * FROM cola_sincronizacion WHERE usuario_id = ? AND estado = ? '
        'AND proximo_intento_utc <= ? ORDER BY id ASC LIMIT 1',
        ['u1', 'pendiente', _z],
      );
      expect(detalle, contains('idx_cola_pendientes'));
    });

    test('los 6 índices del documento existen con su nombre', () async {
      final filas = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'index' "
        "AND name LIKE 'idx_%'",
      );
      expect(filas.map((f) => f['name']).toSet(), {
        'idx_atractivo_activo_nombre',
        'idx_visita_usuario_fecha',
        'idx_visita_usuario_atractivo',
        'idx_favorito_usuario_fecha',
        'idx_reconocimiento_usuario',
        'idx_cola_pendientes',
      });
    });
  });
}
