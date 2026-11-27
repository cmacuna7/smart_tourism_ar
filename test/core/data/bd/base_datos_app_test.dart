// TC-119: apertura de la base de la app (archivo real, FFI), esquema v1 y
// migraciones encadenadas sin pérdida de datos de usuario.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:smart_tourism_ar/core/data/bd/base_datos_app.dart';
import 'package:smart_tourism_ar/core/data/bd/esquema.dart';
import 'package:smart_tourism_ar/core/data/bd/migraciones.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../../fakes/bd_prueba.dart';
import '../../../fakes/datos_prueba.dart';
import '../../../fakes/entorno_bd.dart';

Future<int> _userVersion(Database db) async =>
    (await db.rawQuery('PRAGMA user_version')).first['user_version']! as int;

Future<void> _agregarNota(DatabaseExecutor db) =>
    db.execute('ALTER TABLE ${TablaVisita.tabla} ADD COLUMN nota TEXT');

Future<void> _agregarEtiquetas(DatabaseExecutor db) => db.execute(
  'CREATE TABLE etiqueta_extra (id TEXT PRIMARY KEY, valor TEXT NOT NULL)',
);

void main() {
  sqfliteFfiInit();
  late Directory temporal;
  late String ruta;

  setUp(() {
    temporal = Directory.systemTemp.createTempSync('bd_app_');
    ruta = p.join(temporal.path, 'app.db');
  });

  tearDown(() => temporal.deleteSync(recursive: true));

  group('constantes del esquema', () {
    test('la versión actual es la 1 y no hay migraciones registradas', () {
      expect(kVersionEsquema, 1);
      expect(migracionesApp, isEmpty);
      expect(const BaseDatosApp().version, kVersionEsquema);
      expect(kNombreBaseDatos, endsWith('.db'));
    });

    test('hay una sentencia por tabla y por índice del documento', () {
      expect(sentenciasEsquemaV1, hasLength(9));
      expect(sentenciasIndicesV1, hasLength(6));
    });
  });

  group('abrirPorDefecto', () {
    setUp(() async {
      // Cada archivo de prueba corre en su propio isolate: la fábrica global
      // no necesita restaurarse.
      databaseFactory = databaseFactoryFfi;
      await databaseFactoryFfi.setDatabasesPath(temporal.path);
    });

    test(
      'crea el archivo en el directorio de bases con el esquema v1',
      () async {
        final db = await const BaseDatosApp().abrirPorDefecto();
        addTearDown(db.close);

        expect(
          File(p.join(temporal.path, kNombreBaseDatos)).existsSync(),
          isTrue,
        );
        expect(await _userVersion(db), 1);
        final tablas = await db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type = 'table' "
          "AND name NOT LIKE 'sqlite_%'",
        );
        expect(tablas, hasLength(sentenciasEsquemaV1.length));
      },
    );

    test('las claves foráneas quedan activas en cada apertura', () async {
      final db = await const BaseDatosApp().abrirPorDefecto();
      expect(
        (await db.rawQuery('PRAGMA foreign_keys')).first['foreign_keys'],
        1,
      );
      await db.close();

      final reabierta = await const BaseDatosApp().abrirPorDefecto();
      addTearDown(reabierta.close);
      expect(
        (await reabierta.rawQuery('PRAGMA foreign_keys')).first['foreign_keys'],
        1,
      );
    });

    test('los datos persisten al cerrar y reabrir (RF-02 offline)', () async {
      final db = await const BaseDatosApp().abrirPorDefecto();
      await sembrarUsuario(db);
      await db.close();

      final reabierta = await const BaseDatosApp().abrirPorDefecto();
      addTearDown(reabierta.close);
      expect(await reabierta.query(TablaUsuario.tabla), hasLength(1));
      expect(await _userVersion(reabierta), 1);
    });
  });

  group('crearEsquemaV1', () {
    test(
      'una segunda creación sobre la misma base falla sin corromperla',
      () async {
        final db = await abrirBdPrueba();
        addTearDown(db.close);
        await sembrarUsuario(db);

        await expectLater(
          crearEsquemaV1(db),
          throwsA(isA<DatabaseException>()),
        );

        expect(await db.query(TablaUsuario.tabla), hasLength(1));
      },
    );
  });

  group('migraciones encadenadas', () {
    test(
      'v1 a v3 aplica 2 y 3 en orden y conserva los datos de usuario',
      () async {
        final orden = <int>[];
        final base = BaseDatosApp(
          version: 3,
          migraciones: {
            2: (db) async {
              orden.add(2);
              await _agregarNota(db);
            },
            3: (db) async {
              orden.add(3);
              await _agregarEtiquetas(db);
            },
          },
        );
        final v1 = await const BaseDatosApp().abrir(databaseFactoryFfi, ruta);
        final entorno1 = await _sembrarDatosDeUsuario(v1);
        await v1.close();

        final v3 = await base.abrir(databaseFactoryFfi, ruta);
        addTearDown(v3.close);

        expect(orden, [2, 3]);
        expect(await _userVersion(v3), 3);
        for (final tabla in entorno1.keys) {
          expect(
            Sqflite.firstIntValue(
              await v3.rawQuery('SELECT COUNT(*) FROM $tabla'),
            ),
            entorno1[tabla],
            reason: 'se perdieron filas de $tabla',
          );
        }
        expect(await v3.query('etiqueta_extra'), isEmpty);
      },
    );

    test('una base nueva en v3 ejecuta 2 y 3 tras crear la v1', () async {
      final orden = <int>[];
      final base = BaseDatosApp(
        version: 3,
        migraciones: {
          2: (db) async {
            orden.add(2);
            await _agregarNota(db);
          },
          3: (db) async {
            orden.add(3);
            await _agregarEtiquetas(db);
          },
        },
      );

      final db = await base.abrir(databaseFactoryFfi, inMemoryDatabasePath);
      addTearDown(db.close);

      expect(orden, [2, 3]);
      expect(await _userVersion(db), 3);
    });

    test(
      'si falla la migración 3, se revierte también la 2 y conserva la v1',
      () async {
        final v1 = await const BaseDatosApp().abrir(databaseFactoryFfi, ruta);
        await _sembrarDatosDeUsuario(v1);
        await v1.close();

        final base = BaseDatosApp(
          version: 3,
          migraciones: {
            2: _agregarNota,
            3: (db) => db.execute('ALTER TABLE no_existe ADD COLUMN x TEXT'),
          },
        );
        await expectLater(
          base.abrir(databaseFactoryFfi, ruta),
          throwsA(isA<DatabaseException>()),
        );

        final intacta = await const BaseDatosApp().abrir(
          databaseFactoryFfi,
          ruta,
        );
        addTearDown(intacta.close);
        expect(await _userVersion(intacta), 1);
        final columnas = await intacta.rawQuery('PRAGMA table_info(visita)');
        expect(columnas.map((c) => c['name']), isNot(contains('nota')));
        expect(await intacta.query(TablaVisita.tabla), hasLength(1));
      },
    );

    test(
      'faltar la migración de una versión intermedia aborta la apertura',
      () async {
        final v1 = await const BaseDatosApp().abrir(databaseFactoryFfi, ruta);
        await _sembrarDatosDeUsuario(v1);
        await v1.close();

        const base = BaseDatosApp(
          version: 3,
          migraciones: {3: _agregarEtiquetas},
        );
        await expectLater(
          base.abrir(databaseFactoryFfi, ruta),
          throwsA(isA<MigracionFaltanteException>()),
        );

        final intacta = await const BaseDatosApp().abrir(
          databaseFactoryFfi,
          ruta,
        );
        addTearDown(intacta.close);
        expect(await intacta.query(TablaVisita.tabla), hasLength(1));
      },
    );

    test(
      'el downgrade no toca los datos: se rechaza y la base sigue legible',
      () async {
        final v2 = await const BaseDatosApp(
          version: 2,
          migraciones: {2: _agregarNota},
        ).abrir(databaseFactoryFfi, ruta);
        await _sembrarDatosDeUsuario(v2);
        await v2.close();

        await expectLater(
          const BaseDatosApp().abrir(databaseFactoryFfi, ruta),
          throwsA(isA<DowngradeNoSoportadoException>()),
        );

        final reabierta = await const BaseDatosApp(
          version: 2,
          migraciones: {2: _agregarNota},
        ).abrir(databaseFactoryFfi, ruta);
        addTearDown(reabierta.close);
        expect(await reabierta.query(TablaVisita.tabla), hasLength(1));
        expect(await _userVersion(reabierta), 2);
      },
    );

    test('migrar con desde == hasta no ejecuta nada', () async {
      final db = await abrirBdPrueba();
      addTearDown(db.close);
      var llamadas = 0;

      await migrar(db, 2, 2, {2: (_) async => llamadas++});
      await migrar(db, 3, 2, {2: (_) async => llamadas++});

      expect(llamadas, 0);
    });
  });
}

/// Inserta una fila por cada tabla de datos de usuario y devuelve los
/// recuentos esperados tras migrar.
Future<Map<String, int>> _sembrarDatosDeUsuario(Database db) async {
  await sembrarUsuario(db);
  final entorno = EntornoBd.sobre(db);
  await entorno.atractivos.aplicarLote([
    atractivoPrueba(),
  ], sincronizadoUtc: kAhoraPrueba);
  await entorno.favoritos.marcar(favoritoPrueba());
  await entorno.visitas.registrar(
    visitaPrueba(),
    ventanaDesdeUtc: kAhoraPrueba.subtract(const Duration(hours: 24)),
  );
  await entorno.reconocimientos.registrar(reconocimientoPrueba());
  return {
    TablaUsuario.tabla: 1,
    TablaAtractivo.tabla: 1,
    TablaFavorito.tabla: 1,
    TablaVisita.tabla: 1,
    TablaReconocimiento.tabla: 1,
    // visita + favorito + reconocimiento
    TablaCola.tabla: 3,
  };
}
