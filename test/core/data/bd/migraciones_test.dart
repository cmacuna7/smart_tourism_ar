// TC-119: una base v1 con datos, migrada a v2 de prueba, sin pérdida.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/data/bd/base_datos_app.dart';
import 'package:smart_tourism_ar/core/data/bd/migraciones.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../../fakes/bd_prueba.dart';

/// Migración de prueba: *expand* con una columna con `DEFAULT`.
Future<void> _migrarA2(DatabaseExecutor db) => db.execute(
  'ALTER TABLE ${TablaVisita.tabla} ADD COLUMN nota TEXT DEFAULT NULL',
);

const _baseV2 = BaseDatosApp(version: 2, migraciones: {2: _migrarA2});

void main() {
  sqfliteFfiInit();
  late Directory temporal;
  late String ruta;

  setUp(() {
    temporal = Directory.systemTemp.createTempSync('migraciones_');
    ruta = '${temporal.path}${Platform.pathSeparator}app.db';
  });

  tearDown(() => temporal.deleteSync(recursive: true));

  test('migrar aplica en orden las versiones intermedias', () async {
    final db = await abrirBdPrueba();
    addTearDown(db.close);
    final aplicadas = <int>[];
    await migrar(db, 1, 3, {
      2: (_) async => aplicadas.add(2),
      3: (_) async => aplicadas.add(3),
    });
    expect(aplicadas, [2, 3]);
  });

  test('falta una migración intermedia: error controlado', () async {
    final db = await abrirBdPrueba();
    addTearDown(db.close);
    expect(
      migrar(db, 1, 3, {3: (_) async {}}),
      throwsA(isA<MigracionFaltanteException>()),
    );
  });

  test('onUpgrade migra de v1 a v2 sin perder datos', () async {
    final v1 = await const BaseDatosApp().abrir(databaseFactoryFfi, ruta);
    await sembrarUsuario(v1);
    await v1.close();

    final v2 = await _baseV2.abrir(databaseFactoryFfi, ruta);
    addTearDown(v2.close);
    final usuarios = await v2.query(TablaUsuario.tabla);
    expect(usuarios.single[TablaUsuario.nombre], 'Ana');
    final columnas = await v2.rawQuery('PRAGMA table_info(visita)');
    expect(columnas.map((c) => c['name']), contains('nota'));
    expect((await v2.rawQuery('PRAGMA user_version')).first['user_version'], 2);
  });

  test('una base nueva en v2 aplica la migración tras crear la v1', () async {
    final db = await _baseV2.abrir(databaseFactoryFfi, inMemoryDatabasePath);
    addTearDown(db.close);
    final columnas = await db.rawQuery('PRAGMA table_info(visita)');
    expect(columnas.map((c) => c['name']), contains('nota'));
  });

  test('una migración que falla revierte todo y conserva la v1', () async {
    final v1 = await const BaseDatosApp().abrir(databaseFactoryFfi, ruta);
    await sembrarUsuario(v1);
    await v1.close();

    Future<void> rota(DatabaseExecutor db) async {
      await _migrarA2(db);
      await db.execute('SELECT * FROM tabla_inexistente');
    }

    final base = BaseDatosApp(version: 2, migraciones: {2: rota});
    await expectLater(
      base.abrir(databaseFactoryFfi, ruta),
      throwsA(isA<DatabaseException>()),
    );

    final intacta = await const BaseDatosApp().abrir(databaseFactoryFfi, ruta);
    addTearDown(intacta.close);
    expect(await intacta.query(TablaUsuario.tabla), hasLength(1));
    final columnas = await intacta.rawQuery('PRAGMA table_info(visita)');
    expect(columnas.map((c) => c['name']), isNot(contains('nota')));
  });

  test(
    'abrir una base más nueva que la app lanza un error controlado',
    () async {
      final v2 = await _baseV2.abrir(databaseFactoryFfi, ruta);
      await v2.close();
      await expectLater(
        const BaseDatosApp().abrir(databaseFactoryFfi, ruta),
        throwsA(isA<DowngradeNoSoportadoException>()),
      );
    },
  );

  test('las excepciones describen el problema', () {
    expect(
      const DowngradeNoSoportadoException(2, 1).toString(),
      contains('v2'),
    );
    expect(const MigracionFaltanteException(3).toString(), contains('3'));
  });
}
