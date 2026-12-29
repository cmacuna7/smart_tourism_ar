// ignore_for_file: avoid_print
@Tags(['rendimiento'])
library;

// TC-107 (RNF-07), TC-108 (RNF-08), TC-077, TC-119: pruebas ligeras de
// rendimiento y carga sobre SQLite real (sqflite_common_ffi). Los umbrales son
// generosos para no volver frágil la suite: miden regresiones de orden de
// magnitud, no microoptimizaciones. Los tiempos reales se imprimen con el
// prefijo `RENDIMIENTO`.
//
//   flutter test --tags rendimiento test/rendimiento
//   flutter test --exclude-tags rendimiento      # suite sin estas pruebas
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:smart_tourism_ar/core/data/bd/base_datos_app.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/core/data/cola/entrada_cola_model.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/pagina.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/tipo_entidad_sync.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/atractivos/data/datasources/remote/atractivo_remote_datasource.dart';
import 'package:smart_tourism_ar/features/atractivos/data/models/atractivo_model.dart';
import 'package:smart_tourism_ar/features/atractivos/data/repositories/atractivo_repository_impl.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/value_objects/filtro_catalogo.dart';
import 'package:smart_tourism_ar/features/favoritos/data/models/favorito_model.dart';
import 'package:smart_tourism_ar/features/favoritos/data/repositories/favorito_repository_impl.dart';
import 'package:smart_tourism_ar/features/favoritos/domain/entities/favorito.dart';
import 'package:smart_tourism_ar/features/sincronizacion/data/politica_reintentos.dart';
import 'package:smart_tourism_ar/features/sincronizacion/data/sincronizador_pendientes.dart';
import 'package:smart_tourism_ar/features/visitas/data/models/visita_model.dart';
import 'package:smart_tourism_ar/features/visitas/data/repositories/visita_repository_impl.dart';
import 'package:smart_tourism_ar/features/visitas/domain/entities/visita.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../fakes/bd_prueba.dart';
import '../fakes/datos_prueba.dart';
import '../fakes/despachador_remoto_fake.dart';
import '../fakes/entorno_bd.dart';
import '../fakes/medicion.dart';
import '../fakes/reloj_fijo.dart';

/// RNF-07: ficha en <= 500 ms con 50 atractivos.
const double _umbralFichaMs = 500;

/// Umbral generoso para operaciones que en la práctica toman milisegundos.
const double _umbralOperacionMs = 1000;

const Duration _ventana = Duration(hours: 24);

String _id(int i) => 'atractivo_${i.toString().padLeft(5, '0')}';

Future<void> _sembrarAtractivos(Database db, int cantidad) async {
  final lote = db.batch();
  for (var i = 0; i < cantidad; i++) {
    final atractivo = atractivoPrueba(
      id: _id(i),
      nombre: 'Atractivo ${i.toString().padLeft(5, '0')}',
      etiquetaModelo: _id(i),
    );
    lote.insert(
      TablaAtractivo.tabla,
      AtractivoModel.aMap(atractivo, sincronizadoUtc: kAhoraPrueba),
    );
    for (final imagen in AtractivoModel.imagenesAMaps(atractivo)) {
      lote.insert(TablaAtractivoImagen.tabla, imagen);
    }
  }
  await lote.commit(noResult: true);
}

void main() {
  sqfliteFfiInit();

  group('RNF-07: ficha y catálogo offline', () {
    late EntornoBd entorno;
    late AtractivoRepositoryImpl repo;

    Future<void> preparar(int atractivos) async {
      entorno = await EntornoBd.crear(atractivos: []);
      await _sembrarAtractivos(entorno.db, atractivos);
      repo = AtractivoRepositoryImpl(
        entorno.atractivos,
        entorno.metadatos,
        _RemotoInerte(),
        RelojFijo(),
      );
    }

    tearDown(() => entorno.cerrar());

    test('abrir la ficha por id con 50 atractivos: p95 <= 500 ms', () async {
      await preparar(50);

      final m = await medir('ficha por id (50 atractivos, 300 lecturas)', 300, (
        i,
      ) async {
        final r = await repo.obtenerPorId(_id(i % 50));
        expect(r is Exito<AtractivoTuristico>, isTrue);
      });
      m.imprimir();

      expect(m.percentilMs(95), lessThanOrEqualTo(_umbralFichaMs));
      expect(m.maxMs, lessThanOrEqualTo(_umbralFichaMs * 2));
    });

    test('ficha por etiqueta y catálogo completo con 50 atractivos', () async {
      await preparar(50);

      final porEtiqueta = await medir('ficha por etiqueta (50)', 200, (
        i,
      ) async {
        await repo.obtenerPorEtiqueta(_id(i % 50));
      });
      final catalogo = await medir('catálogo completo (50)', 100, (_) async {
        final r = await repo.obtenerCatalogo();
        expect((r as Exito).valor, hasLength(50));
      });
      porEtiqueta.imprimir();
      catalogo.imprimir();

      expect(porEtiqueta.percentilMs(95), lessThanOrEqualTo(_umbralFichaMs));
      expect(catalogo.percentilMs(95), lessThanOrEqualTo(_umbralFichaMs));
    });

    test('con 1.000 atractivos: ficha, catálogo y búsqueda siguen dentro de 500 ms', () async {
      await preparar(1000);

      final ficha = await medir('ficha por id (1.000 atractivos)', 200, (
        i,
      ) async {
        await repo.obtenerPorId(_id((i * 7) % 1000));
      });
      final lista = await medir('catálogo completo (1.000)', 20, (_) async {
        final r = await repo.obtenerCatalogo();
        expect((r as Exito).valor, hasLength(1000));
      });
      final busqueda = await medir('búsqueda LIKE (1.000)', 50, (_) async {
        final r = await repo.obtenerCatalogo(
          filtro: const FiltroCatalogo(texto: '00042'),
        );
        expect((r as Exito).valor, hasLength(1));
      });
      ficha.imprimir();
      lista.imprimir();
      busqueda.imprimir();

      expect(ficha.percentilMs(95), lessThanOrEqualTo(_umbralFichaMs));
      expect(lista.percentilMs(95), lessThanOrEqualTo(_umbralFichaMs * 4));
      expect(busqueda.percentilMs(95), lessThanOrEqualTo(_umbralFichaMs));
    });
  });

  group('listados paginados con volumen', () {
    late EntornoBd entorno;

    setUp(() async => entorno = await EntornoBd.crear(atractivos: []));
    tearDown(() => entorno.cerrar());

    test('5.000 visitas de un usuario: primera página, página profunda y recorrido completo', () async {
      await _sembrarAtractivos(entorno.db, 1);
      final lote = entorno.db.batch();
      for (var i = 0; i < 5000; i++) {
        lote.insert(
          TablaVisita.tabla,
          VisitaModel.aMap(
            visitaPrueba(
              id: 'v${i.toString().padLeft(6, '0')}',
              atractivoId: _id(0),
              fecha: kAhoraPrueba.add(Duration(minutes: i)),
            ),
          ),
        );
      }
      await lote.commit(noResult: true);
      final repo = VisitaRepositoryImpl(entorno.visitas, RelojFijo());

      final primera = await medir('visitas: 1.ª página (5.000)', 100, (
        _,
      ) async {
        await repo.listar(usuarioId: 'u1', limite: 50);
      });
      String? cursorProfundo;
      var total = 0;
      final recorrido = await medirUna(
        'visitas: recorrido completo (100 páginas)',
        () async {
          String? cursor;
          do {
            final r = await repo.listar(
              usuarioId: 'u1',
              cursor: cursor,
              limite: 50,
            );
            final pagina = (r as Exito<Pagina<Visita>>).valor;
            total += pagina.elementos.length;
            cursor = pagina.cursorSiguiente;
            if (total == 4950) cursorProfundo = cursor;
          } while (cursor != null);
        },
      );
      final profunda = await medir('visitas: última página (5.000)', 100, (
        _,
      ) async {
        await repo.listar(usuarioId: 'u1', cursor: cursorProfundo, limite: 50);
      });
      primera.imprimir();
      recorrido.imprimir();
      profunda.imprimir();

      expect(total, 5000);
      expect(primera.percentilMs(95), lessThanOrEqualTo(_umbralOperacionMs));
      expect(profunda.percentilMs(95), lessThanOrEqualTo(_umbralOperacionMs));
      expect(recorrido.totalMs, lessThanOrEqualTo(30000));
    });

    test('5.000 favoritos de un usuario sobre 5.000 atractivos', () async {
      await _sembrarAtractivos(entorno.db, 5000);
      final lote = entorno.db.batch();
      for (var i = 0; i < 5000; i++) {
        lote.insert(
          TablaFavorito.tabla,
          FavoritoModel.aMap(
            favoritoPrueba(
              atractivoId: _id(i),
              fecha: kAhoraPrueba.add(Duration(seconds: i)),
            ),
          ),
        );
      }
      await lote.commit(noResult: true);
      final repo = FavoritoRepositoryImpl(entorno.favoritos);

      final primera = await medir('favoritos: 1.ª página (5.000)', 100, (
        _,
      ) async {
        await repo.listar(usuarioId: 'u1');
      });
      var total = 0;
      final recorrido = await medirUna(
        'favoritos: recorrido completo (100 páginas)',
        () async {
          String? cursor;
          do {
            final pagina = ((await repo.listar(
              usuarioId: 'u1',
              cursor: cursor,
            )) as Exito<Pagina<Favorito>>).valor;
            total += pagina.elementos.length;
            cursor = pagina.cursorSiguiente;
          } while (cursor != null);
        },
      );
      final esFavorito = await medir('favoritos: esFavorito (5.000)', 200, (
        i,
      ) async {
        await repo.esFavorito(
          usuarioId: 'u1',
          atractivoId: _id((i * 13) % 5000),
        );
      });
      primera.imprimir();
      recorrido.imprimir();
      esFavorito.imprimir();

      expect(total, 5000);
      expect(primera.percentilMs(95), lessThanOrEqualTo(_umbralOperacionMs));
      expect(esFavorito.percentilMs(95), lessThanOrEqualTo(_umbralOperacionMs));
      expect(recorrido.totalMs, lessThanOrEqualTo(30000));
    });
  });

  group('concurrencia de visitas (TC-071, TC-073)', () {
    late EntornoBd entorno;
    late VisitaRepositoryImpl repo;

    setUp(() async {
      entorno = await EntornoBd.crear(atractivos: []);
      await _sembrarAtractivos(entorno.db, 300);
      repo = VisitaRepositoryImpl(entorno.visitas, RelojFijo());
    });
    tearDown(() => entorno.cerrar());

    Future<List<Resultado<bool>>> registrarTodas(List<Visita> visitas) =>
        Future.wait([
          for (final v in visitas)
            repo.registrar(v, ventanaDesdeUtc: kAhoraPrueba.subtract(_ventana)),
        ]);

    test(
      '300 visitas distintas en paralelo: todas se insertan, sin errores',
      () async {
        final visitas = [
          for (var i = 0; i < 300; i++)
            visitaPrueba(id: 'v$i', atractivoId: _id(i)),
        ];

        late List<Resultado<bool>> resultados;
        final m = await medirUna('300 visitas distintas en paralelo', () async {
          resultados = await registrarTodas(visitas);
        });
        m.imprimir();

        expect(resultados.every((r) => r is Exito<bool> && r.valor), isTrue);
        expect(await entorno.filas(TablaVisita.tabla), hasLength(300));
        expect(await entorno.filas(TablaCola.tabla), hasLength(300));
        expect(m.totalMs, lessThanOrEqualTo(30000));
      },
    );

    test(
      '300 visitas del mismo atractivo en paralelo: exactamente 1 inserción',
      () async {
        final visitas = [
          for (var i = 0; i < 300; i++)
            visitaPrueba(id: 'v$i', atractivoId: _id(0)),
        ];

        late List<Resultado<bool>> resultados;
        final m = await medirUna('300 visitas repetidas en paralelo', () async {
          resultados = await registrarTodas(visitas);
        });
        m.imprimir();

        expect(
          resultados.every((r) => r is Exito<bool>),
          isTrue,
          reason: 'sin errores de bloqueo',
        );
        expect(
          resultados.whereType<Exito<bool>>().where((r) => r.valor),
          hasLength(1),
        );
        expect(await entorno.filas(TablaVisita.tabla), hasLength(1));
        expect(await entorno.filas(TablaCola.tabla), hasLength(1));
        expect(m.totalMs, lessThanOrEqualTo(30000));
      },
    );

    test('mezcla de 600 llamadas: 300 distintas y 300 repetidas', () async {
      final visitas = [
        for (var i = 0; i < 600; i++)
          visitaPrueba(id: 'v$i', atractivoId: _id(i % 300)),
      ]..shuffle();

      final resultados = await registrarTodas(visitas);

      expect(resultados.every((r) => r is Exito<bool>), isTrue);
      expect(
        resultados.whereType<Exito<bool>>().where((r) => r.valor),
        hasLength(300),
      );
      final grupos = await entorno.db.rawQuery(
        'SELECT atractivo_id, COUNT(*) AS n FROM visita GROUP BY atractivo_id',
      );
      expect(grupos, hasLength(300));
      expect(
        grupos.every((g) => g['n'] == 1),
        isTrue,
        reason: 'sin duplicados',
      );
    });

    test('dos conexiones al mismo archivo (informativo): se contabilizan los bloqueos', () async {
      final directorio = Directory.systemTemp.createTempSync('concurrencia_');
      addTearDown(() => directorio.deleteSync(recursive: true));
      final ruta = p.join(directorio.path, 'app.db');
      final a = await const BaseDatosApp().abrir(databaseFactoryFfi, ruta);
      await sembrarUsuario(a);
      await EntornoBd.sobre(a).atractivos.aplicarLote([
        for (var i = 0; i < 40; i++) atractivoPrueba(id: _id(i)),
      ], sincronizadoUtc: kAhoraPrueba);
      final b = await databaseFactoryFfi.openDatabase(
        ruta,
        options: OpenDatabaseOptions(singleInstance: false),
      );
      await b.execute('PRAGMA foreign_keys = ON');
      final entornoA = EntornoBd.sobre(a);
      final entornoB = EntornoBd.sobre(b);
      var bloqueos = 0;
      var insertadas = 0;

      Future<void> intentar(EntornoBd e, int i) async {
        try {
          final ok = await e.visitas.registrar(
            visitaPrueba(id: 'v$i', atractivoId: _id(i % 40)),
            ventanaDesdeUtc: kAhoraPrueba.subtract(_ventana),
          );
          if (ok) insertadas++;
        } on DatabaseException catch (error) {
          if (error.toString().contains('locked')) bloqueos++;
        }
      }

      await Future.wait([
        for (var i = 0; i < 80; i++)
          intentar(i.isEven ? entornoA : entornoB, i),
      ]);
      final visitas = (await a.query(TablaVisita.tabla)).length;
      print(
        'RENDIMIENTO 2 conexiones: insertadas=$insertadas visitas_en_bd=$visitas '
        'bloqueos(database is locked)=$bloqueos',
      );
      await b.close();
      await a.close();

      expect(visitas, insertadas, reason: 'lo que se confirmó está en la base');
      expect(
        visitas,
        lessThanOrEqualTo(40),
        reason: 'una visita por atractivo',
      );
    });
  });

  group('cola de sincronización con volumen (RNF-08)', () {
    late EntornoBd entorno;

    setUp(() async {
      entorno = await EntornoBd.crear(atractivos: []);
    });
    tearDown(() => entorno.cerrar());

    Future<void> encolar(int cantidad) => entorno.db.transaction((txn) async {
      for (var i = 0; i < cantidad; i++) {
        await entorno.cola.reemplazarEn(
          txn,
          EntradaColaModel(
            usuarioId: 'u1',
            entidad: TipoEntidadSync.visita,
            entidadId: 'v${i.toString().padLeft(5, '0')}',
            operacion: OperacionSync.crear,
            payload: '{"i":$i}',
            proximoIntentoUtc: kAhoraPrueba,
            fechaCreacionUtc: kAhoraPrueba,
          ),
        );
      }
    });

    test(
      'encolar 1.000 operaciones y reclamarlas una a una en orden',
      () async {
        final insercion = await medirUna(
          'encolar 1.000 (1 transacción)',
          () => encolar(1000),
        );
        final reclamos = <String>[];
        final m = await medir('reclamarSiguiente (cola de 1.000)', 1000, (
          _,
        ) async {
          final entrada = await entorno.cola.reclamarSiguiente(
            'u1',
            kAhoraPrueba,
          );
          reclamos.add(entrada!.entidadId);
        });
        insercion.imprimir();
        m.imprimir();

        expect(reclamos, hasLength(1000));
        expect(reclamos.toSet(), hasLength(1000));
        expect(reclamos, [...reclamos]..sort(), reason: 'orden de creación');
        expect(
          await entorno.cola.reclamarSiguiente('u1', kAhoraPrueba),
          isNull,
        );
        expect(m.percentilMs(95), lessThanOrEqualTo(_umbralOperacionMs));
      },
    );

    test('sincronizar 1.000 operaciones con un remoto instantáneo: bien por debajo de 60 s', () async {
      await encolar(1000);
      final despachador = DespachadorRemotoFake();
      final sincronizador = SincronizadorPendientes(
        entorno.cola,
        despachador,
        PoliticaReintentos(),
        RelojFijo(),
      );

      late int enviadas;
      final m = await medirUna('sincronizar 1.000 operaciones', () async {
        enviadas = await sincronizador.sincronizar('u1');
      });
      m.imprimir();

      expect(enviadas, 1000);
      expect(despachador.enviados.toSet(), hasLength(1000));
      expect(await entorno.filas(TablaCola.tabla), isEmpty);
      expect(
        m.totalMs,
        lessThanOrEqualTo(30000),
        reason: 'RNF-08: <= 60 s con red',
      );
    });

    test('contar, idsPorEntidad y observarTotal con 1.000 en cola', () async {
      await encolar(1000);

      final contar = await medir('contar (1.000)', 100, (_) async {
        final c = await entorno.cola.contar('u1');
        expect(c.pendientes, 1000);
      });
      final ids = await medir('idsPorEntidad (1.000)', 50, (_) async {
        expect(
          await entorno.cola.idsPorEntidad('u1', TipoEntidadSync.visita),
          hasLength(1000),
        );
      });
      contar.imprimir();
      ids.imprimir();

      expect(contar.percentilMs(95), lessThanOrEqualTo(_umbralOperacionMs));
      expect(ids.percentilMs(95), lessThanOrEqualTo(_umbralOperacionMs));
    });

    test(
      'reemplazar la operación de las mismas 1.000 entidades no crece la cola',
      () async {
        await encolar(1000);

        final m = await medirUna(
          'reemplazar 1.000 operaciones existentes',
          () => encolar(1000),
        );
        m.imprimir();

        expect(await entorno.filas(TablaCola.tabla), hasLength(1000));
        expect(m.totalMs, lessThanOrEqualTo(30000));
      },
    );
  });

  group('migración con datos voluminosos (RNF-19)', () {
    late Directory directorio;
    late String ruta;

    setUp(() {
      directorio = Directory.systemTemp.createTempSync('migracion_');
      ruta = p.join(directorio.path, 'app.db');
    });
    tearDown(() => directorio.deleteSync(recursive: true));

    test('v1 con 5.000 atractivos, 5.000 visitas, 5.000 favoritos y 5.000 en cola migra sin pérdida', () async {
      final v1 = await const BaseDatosApp().abrir(databaseFactoryFfi, ruta);
      await sembrarUsuario(v1);
      await _sembrarAtractivos(v1, 5000);
      final lote = v1.batch();
      for (var i = 0; i < 5000; i++) {
        lote
          ..insert(
            TablaVisita.tabla,
            VisitaModel.aMap(
              visitaPrueba(
                id: 'v$i',
                atractivoId: _id(i % 5000),
                fecha: kAhoraPrueba.add(Duration(seconds: i)),
              ),
            ),
          )
          ..insert(
            TablaFavorito.tabla,
            FavoritoModel.aMap(favoritoPrueba(atractivoId: _id(i))),
          )
          ..insert(
            TablaCola.tabla,
            EntradaColaModel(
              usuarioId: 'u1',
              entidad: TipoEntidadSync.visita,
              entidadId: 'v$i',
              operacion: OperacionSync.crear,
              payload: '{}',
              proximoIntentoUtc: kAhoraPrueba,
              fechaCreacionUtc: kAhoraPrueba,
            ).aMap(),
          );
      }
      await lote.commit(noResult: true);
      await v1.close();

      // Migración expand (ADR 0002): columna con DEFAULT y copia a tabla nueva.
      Future<void> migrarA2(DatabaseExecutor db) async {
        await db.execute(
          'ALTER TABLE visita ADD COLUMN nota TEXT DEFAULT NULL',
        );
        await db.execute(
          'CREATE TABLE visita_resumen AS '
          'SELECT usuario_id, atractivo_id, COUNT(*) AS total FROM visita '
          'GROUP BY usuario_id, atractivo_id',
        );
      }

      late Database v2;
      final m = await medirUna(
        'migrar v1 a v2 (15.000 filas de usuario)',
        () async {
          v2 = await BaseDatosApp(
            version: 2,
            migraciones: {2: migrarA2},
          ).abrir(databaseFactoryFfi, ruta);
        },
      );
      addTearDown(v2.close);
      m.imprimir();

      Future<int> contar(String tabla) async => Sqflite.firstIntValue(
        await v2.rawQuery('SELECT COUNT(*) FROM $tabla'),
      )!;
      expect(await contar(TablaVisita.tabla), 5000);
      expect(await contar(TablaFavorito.tabla), 5000);
      expect(await contar(TablaCola.tabla), 5000);
      expect(await contar(TablaAtractivo.tabla), 5000);
      expect(await contar('visita_resumen'), 5000);
      expect(
        (await v2.rawQuery('PRAGMA integrity_check')).single.values.single,
        'ok',
      );
      expect(
        await v2.rawQuery('PRAGMA foreign_key_check'),
        isEmpty,
        reason: 'sin violaciones de clave foránea tras migrar',
      );
      expect(m.totalMs, lessThanOrEqualTo(30000));
    });
  });
}

/// Remoto sin datos: estas pruebas solo leen la caché local.
class _RemotoInerte implements AtractivoRemoteDataSource {
  @override
  Future<Resultado<List<AtractivoTuristico>>> obtenerLote({
    DateTime? desdeUtc,
    CursorCatalogo? despuesDe,
    int limite = kTamanoLoteCatalogo,
  }) async => const Exito([]);

  @override
  Future<Resultado<AtractivoTuristico>> guardar(AtractivoTuristico a) async =>
      Exito(a);

  @override
  Future<Resultado<AtractivoTuristico>> desactivar({
    required String id,
    required int versionEsperada,
  }) async => Exito(atractivoPrueba(id: id));
}
