// TC-010 a TC-016, TC-086, TC-119: bordes de la caché del catálogo en SQLite
// (filtros, upsert por versión, atomicidad del lote, cursor incremental).
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/coordenada.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/atractivos/data/datasources/local/metadatos_sync_local_datasource.dart';
import 'package:smart_tourism_ar/features/atractivos/data/datasources/remote/atractivo_remote_datasource.dart';
import 'package:smart_tourism_ar/features/atractivos/data/repositories/atractivo_repository_impl.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/imagen_atractivo.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/value_objects/filtro_catalogo.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/value_objects/resumen_refresco.dart';
import 'package:sqflite/sqflite.dart';

import '../../../fakes/datos_prueba.dart';
import '../../../fakes/entorno_bd.dart';
import '../../../fakes/reloj_fijo.dart';

/// Servidor mínimo: devuelve lotes preparados en orden.
class _RemotoPorLotes implements AtractivoRemoteDataSource {
  _RemotoPorLotes(this.lotes);

  final List<Resultado<List<AtractivoTuristico>>> lotes;
  final List<String?> despuesDeId = [];
  Resultado<AtractivoTuristico>? respuestaGuardar;
  Resultado<AtractivoTuristico>? respuestaDesactivar;

  @override
  Future<Resultado<List<AtractivoTuristico>>> obtenerLote({
    DateTime? desdeUtc,
    CursorCatalogo? despuesDe,
    int limite = kTamanoLoteCatalogo,
  }) async {
    despuesDeId.add(despuesDe?.id);
    return lotes.isEmpty ? const Exito([]) : lotes.removeAt(0);
  }

  @override
  Future<Resultado<AtractivoTuristico>> guardar(AtractivoTuristico a) async =>
      respuestaGuardar ?? Exito(a);

  @override
  Future<Resultado<AtractivoTuristico>> desactivar({
    required String id,
    required int versionEsperada,
  }) async => respuestaDesactivar ?? Exito(atractivoPrueba(id: id));
}

List<AtractivoTuristico> _generar(int n, {int desde = 0}) => [
  for (var i = desde; i < desde + n; i++)
    atractivoPrueba(
      id: 'atractivo_${i.toString().padLeft(4, '0')}',
      nombre: 'Atractivo $i',
      fecha: DateTime.utc(2026, 11).add(Duration(seconds: i)),
    ),
];

void main() {
  late EntornoBd entorno;

  setUp(() async => entorno = await EntornoBd.crear(atractivos: []));
  tearDown(() => entorno.cerrar());

  Future<List<String>> nombres(FiltroCatalogo filtro) async =>
      (await entorno.atractivos.obtenerCatalogo(filtro))
          .map((a) => a.nombre)
          .toList();

  Future<void> aplicar(List<AtractivoTuristico> lote, {DateTime? cursor}) =>
      entorno.atractivos.aplicarLote(
        lote,
        sincronizadoUtc: kAhoraPrueba,
        cursorUtc: cursor,
      );

  test('el catálogo vacío devuelve una lista vacía', () async {
    expect(
      await entorno.atractivos.obtenerCatalogo(const FiltroCatalogo()),
      isEmpty,
    );
  });

  group('filtros del catálogo', () {
    setUp(() async {
      await aplicar([
        atractivoPrueba(id: 'a_uno', nombre: 'Basílica 100% Quito'),
        atractivoPrueba(id: 'a_dos', nombre: 'Plaza_Grande'),
        atractivoPrueba(id: 'a_tres', nombre: r'Ruta\Norte'),
        atractivoPrueba(id: 'a_cuatro', nombre: 'Panecillo', activo: false),
        atractivoPrueba(id: 'a_cinco', nombre: 'zeta final'),
      ]);
    });

    test('el backslash se busca como texto literal', () async {
      expect(await nombres(const FiltroCatalogo(texto: r'\')), [r'Ruta\Norte']);
      expect(await nombres(const FiltroCatalogo(texto: r'a\N')), [
        r'Ruta\Norte',
      ]);
    });

    test('% y _ solos solo coinciden con nombres que los contengan', () async {
      expect(await nombres(const FiltroCatalogo(texto: '%')), [
        'Basílica 100% Quito',
      ]);
      expect(await nombres(const FiltroCatalogo(texto: '_')), ['Plaza_Grande']);
      expect(await nombres(const FiltroCatalogo(texto: '%%')), isEmpty);
      expect(await nombres(const FiltroCatalogo(texto: '__')), isEmpty);
    });

    test('un texto en blanco o con espacios laterales se recorta', () async {
      final todos = await nombres(const FiltroCatalogo());
      expect(await nombres(const FiltroCatalogo(texto: '   ')), todos);
      expect(await nombres(const FiltroCatalogo(texto: '')), todos);
      expect(await nombres(const FiltroCatalogo(texto: '  zeta  ')), [
        'zeta final',
      ]);
    });

    test('combina texto, categoría y soloActivos', () async {
      final soloInactivosVisibles = await nombres(
        const FiltroCatalogo(texto: 'pane', soloActivos: false),
      );
      expect(soloInactivosVisibles, ['Panecillo']);
      expect(await nombres(const FiltroCatalogo(texto: 'pane')), isEmpty);
      expect(
        await nombres(
          const FiltroCatalogo(
            texto: 'quito',
            categoria: CategoriaAtractivo.sitioHistorico,
          ),
        ),
        ['Basílica 100% Quito'],
      );
      expect(
        await nombres(
          const FiltroCatalogo(
            texto: 'quito',
            categoria: CategoriaAtractivo.museo,
          ),
        ),
        isEmpty,
      );
    });

    test('el orden por nombre ignora mayúsculas ASCII', () async {
      final todos = await nombres(const FiltroCatalogo());
      expect(todos.first, 'Basílica 100% Quito');
      expect(todos.last, 'zeta final');
    });

    test('un id o etiqueta inexistente devuelve null sin lanzar', () async {
      expect(await entorno.atractivos.obtenerPorId('no_existe'), isNull);
      expect(await entorno.atractivos.obtenerPorId(''), isNull);
      expect(await entorno.atractivos.obtenerPorEtiqueta('nada'), isNull);
    });

    test('una inyección en el id no altera la consulta', () async {
      expect(await entorno.atractivos.obtenerPorId("a_uno' OR '1'='1"), isNull);
      expect(await entorno.filas(TablaAtractivo.tabla), hasLength(5));
    });
  });

  group('aplicarLote', () {
    test('un lote vacío no cambia nada y no mueve el cursor', () async {
      final resumen = await entorno.atractivos.aplicarLote(
        const [],
        sincronizadoUtc: kAhoraPrueba,
      );

      expect(
        (resumen.nuevos, resumen.actualizados, resumen.desactivados),
        (0, 0, 0),
      );
      expect(await entorno.metadatos.leerFecha(kClaveCursorCatalogo), isNull);
    });

    test('el mismo id dos veces en un lote: gana la versión mayor', () async {
      final resumen = await entorno.atractivos.aplicarLote([
        atractivoPrueba(nombre: 'Primera'),
        atractivoPrueba(
          nombre: 'Segunda',
          version: 2,
          fecha: DateTime.utc(2026, 12),
        ),
      ], sincronizadoUtc: kAhoraPrueba);

      expect((resumen.nuevos, resumen.actualizados), (1, 1));
      final guardado = await entorno.atractivos.obtenerPorId('atractivo_uno');
      expect(guardado?.nombre, 'Segunda');
      expect(guardado?.version, 2);
    });

    test(
      'un lote con etiqueta duplicada falla entero y no deja restos',
      () async {
        await aplicar([
          atractivoPrueba(id: 'a_existente', etiquetaModelo: 'et'),
        ]);

        await expectLater(
          aplicar([
            atractivoPrueba(id: 'a_nuevo_1'),
            // Decisión de diseño (hallazgo 6): la etiqueta repetida ya no
            // falla (gana el servidor); la UNIQUE se provoca con `orden`
            // repetido en las imágenes.
            atractivoPrueba(
              id: 'a_nuevo_2',
              imagenes: [
                ImagenAtractivo(orden: 0, rutaAsset: 'assets/a.jpg'),
                ImagenAtractivo(orden: 0, rutaAsset: 'assets/b.jpg'),
              ],
            ),
          ], cursor: DateTime.utc(2027)),
          throwsA(isA<DatabaseException>()),
        );

        final ids = (await entorno.filas(TablaAtractivo.tabla))
            .map((f) => f[TablaAtractivo.id])
            .toSet();
        expect(ids, {'a_existente'}, reason: 'la transacción se revierte');
        expect(await entorno.metadatos.leerFecha(kClaveCursorCatalogo), isNull);
      },
    );

    test(
      'una actualización con menos imágenes elimina las sobrantes',
      () async {
        await aplicar([atractivoPrueba()]);
        expect(await entorno.filas(TablaAtractivoImagen.tabla), hasLength(2));

        await aplicar([
          atractivoPrueba(
            version: 2,
            fecha: DateTime.utc(2026, 12),
            imagenes: [ImagenAtractivo(orden: 0, rutaAsset: 'assets/x.jpg')],
          ),
        ]);
        expect(await entorno.filas(TablaAtractivoImagen.tabla), hasLength(1));

        await aplicar([
          atractivoPrueba(
            version: 3,
            fecha: DateTime.utc(2026, 12, 2),
            imagenes: const [],
          ),
        ]);
        expect(await entorno.filas(TablaAtractivoImagen.tabla), isEmpty);
        final leido = await entorno.atractivos.obtenerPorId('atractivo_uno');
        expect(leido?.imagenes, isEmpty);
      },
    );

    test('hasta 10 imágenes se guardan y se leen en orden', () async {
      final imagenes = [
        for (var i = 9; i >= 0; i--)
          ImagenAtractivo(orden: i, rutaAsset: 'assets/i$i.jpg'),
      ];
      await aplicar([atractivoPrueba(imagenes: imagenes)]);

      final leido = await entorno.atractivos.obtenerPorId('atractivo_uno');

      expect(leido!.imagenes.map((i) => i.orden), List.generate(10, (i) => i));
    });

    test(
      'una baja y su posterior reactivación pasan por activo=0 y activo=1',
      () async {
        await aplicar([atractivoPrueba()]);

        final baja = await entorno.atractivos.aplicarLote([
          atractivoPrueba(
            version: 2,
            activo: false,
            fecha: DateTime.utc(2026, 12),
          ),
        ], sincronizadoUtc: kAhoraPrueba);
        expect(baja.desactivados, 1);
        expect(
          await entorno.atractivos.obtenerCatalogo(const FiltroCatalogo()),
          isEmpty,
        );

        final alta = await entorno.atractivos.aplicarLote([
          atractivoPrueba(version: 3, fecha: DateTime.utc(2026, 12, 2)),
        ], sincronizadoUtc: kAhoraPrueba);
        expect(alta.actualizados, 1);
        expect(
          await entorno.atractivos.obtenerCatalogo(const FiltroCatalogo()),
          hasLength(1),
        );
      },
    );

    test(
      'un atractivo inactivo nuevo cuenta como desactivado, no como nuevo',
      () async {
        final resumen = await entorno.atractivos.aplicarLote([
          atractivoPrueba(activo: false),
        ], sincronizadoUtc: kAhoraPrueba);

        expect((resumen.nuevos, resumen.desactivados), (0, 1));
      },
    );

    test(
      'guarda y recupera las coordenadas extremas sin perder precisión',
      () async {
        await aplicar([
          atractivoPrueba(
            id: 'polo_sur',
            ubicacion: const Coordenada(latitud: -90, longitud: -180),
          ),
          atractivoPrueba(
            id: 'precision',
            ubicacion: const Coordenada(
              latitud: -0.215012345,
              longitud: -78.5075,
            ),
          ),
        ]);

        expect(
          (await entorno.atractivos.obtenerPorId('polo_sur'))!.ubicacion,
          const Coordenada(latitud: -90, longitud: -180),
        );
        expect(
          (await entorno.atractivos.obtenerPorId('precision'))!
              .ubicacion
              .latitud,
          -0.215012345,
        );
      },
    );

    test(
      'la fecha de sincronización es la del reloj, no la del servidor',
      () async {
        await aplicar([atractivoPrueba(fecha: DateTime.utc(2020))]);

        final fila = (await entorno.filas(TablaAtractivo.tabla)).single;

        expect(
          fila[TablaAtractivo.fechaSincronizacionUtc],
          '2026-11-26T12:00:00.000Z',
        );
        expect(
          fila[TablaAtractivo.fechaActualizacionUtc],
          '2020-01-01T00:00:00.000Z',
        );
      },
    );

    test('actualizar no borra visitas ni favoritos (nunca REPLACE)', () async {
      await aplicar([atractivoPrueba()]);
      await entorno.favoritos.marcar(favoritoPrueba());
      await entorno.visitas.registrar(
        visitaPrueba(),
        ventanaDesdeUtc: kAhoraPrueba.subtract(const Duration(hours: 24)),
      );

      await aplicar([
        atractivoPrueba(
          version: 2,
          fecha: DateTime.utc(2026, 12),
          nombre: 'Nuevo',
        ),
      ]);

      expect(await entorno.filas(TablaFavorito.tabla), hasLength(1));
      expect(await entorno.filas(TablaVisita.tabla), hasLength(1));
    });
  });

  group('cursor de sincronización', () {
    test('el cursor guardado en el lote es el máximo, aunque el lote venga desordenado', () async {
      final lote = _generar(3).reversed.toList();
      final repo = AtractivoRepositoryImpl(
        entorno.atractivos,
        entorno.metadatos,
        _RemotoPorLotes([Exito(lote)]),
        RelojFijo(),
      );

      await repo.refrescarCatalogo();

      expect(
        await entorno.metadatos.leerFecha(kClaveCursorCatalogo),
        DateTime.utc(2026, 11, 1, 0, 0, 2),
      );
    });

    test('un cursor igual o anterior no retrocede ni reescribe', () async {
      await aplicar([], cursor: DateTime.utc(2026, 11, 5));
      await aplicar([], cursor: DateTime.utc(2026, 11, 5));
      await aplicar([], cursor: DateTime.utc(2026, 11, 4));

      expect(
        await entorno.metadatos.leerFecha(kClaveCursorCatalogo),
        DateTime.utc(2026, 11, 5),
      );
      expect(await entorno.filas(TablaMetadatosSync.tabla), hasLength(1));
    });

    test('un cursor en 1 ms posterior sí avanza', () async {
      await aplicar([], cursor: DateTime.utc(2026, 11, 5));
      await aplicar([], cursor: DateTime.utc(2026, 11, 5, 0, 0, 0, 1));

      expect(
        await entorno.metadatos.leerFecha(kClaveCursorCatalogo),
        DateTime.utc(2026, 11, 5, 0, 0, 0, 1),
      );
    });

    test('un valor corrupto en metadatos es un FormatException', () async {
      await entorno.db.insert(TablaMetadatosSync.tabla, {
        TablaMetadatosSync.clave: kClaveCursorCatalogo,
        TablaMetadatosSync.valor: 'no-es-fecha',
      });

      await expectLater(
        entorno.metadatos.leerFecha(kClaveCursorCatalogo),
        throwsFormatException,
      );
    });

    test('un valor sin UTC en metadatos se rechaza', () async {
      await entorno.db.insert(TablaMetadatosSync.tabla, {
        TablaMetadatosSync.clave: kClaveCursorCatalogo,
        TablaMetadatosSync.valor: '2026-11-05T00:00:00.000',
      });

      await expectLater(
        entorno.metadatos.leerFecha(kClaveCursorCatalogo),
        throwsFormatException,
      );
    });

    test('un cursor corrupto hace que refrescar devuelva un Failure, no una excepción', () async {
      await entorno.db.insert(TablaMetadatosSync.tabla, {
        TablaMetadatosSync.clave: kClaveCursorCatalogo,
        TablaMetadatosSync.valor: 'basura',
      });
      final repo = AtractivoRepositoryImpl(
        entorno.atractivos,
        entorno.metadatos,
        _RemotoPorLotes([]),
        RelojFijo(),
      );

      final r = await repo.refrescarCatalogo();

      expect((r as Fallo).failure, isA<DatosInvalidosFailure>());
    });

    test('claves distintas no se pisan', () async {
      await MetadatosSyncLocalDataSource.avanzarFechaEn(
        entorno.db,
        'a',
        DateTime.utc(2026),
      );
      await MetadatosSyncLocalDataSource.avanzarFechaEn(
        entorno.db,
        'b',
        DateTime.utc(2025),
      );

      expect(await entorno.metadatos.leerFecha('a'), DateTime.utc(2026));
      expect(await entorno.metadatos.leerFecha('b'), DateTime.utc(2025));
    });
  });

  group('refrescarCatalogo (bordes del servidor)', () {
    AtractivoRepositoryImpl repoCon(_RemotoPorLotes remoto) =>
        AtractivoRepositoryImpl(
          entorno.atractivos,
          entorno.metadatos,
          remoto,
          RelojFijo(),
        );

    test('servidor vacío: resumen en ceros y una sola petición', () async {
      final remoto = _RemotoPorLotes([const Exito([])]);

      final r = await repoCon(remoto).refrescarCatalogo();

      final resumen = (r as Exito<ResumenRefresco>).valor;
      expect(
        (resumen.nuevos, resumen.actualizados, resumen.desactivados),
        (0, 0, 0),
      );
      expect(remoto.despuesDeId, [null]);
    });

    test(
      '99 documentos: una petición; 100: una más para confirmar el final',
      () async {
        final r99 = _RemotoPorLotes([Exito(_generar(99))]);
        await repoCon(r99).refrescarCatalogo();
        expect(r99.despuesDeId, hasLength(1));

        final r100 = _RemotoPorLotes([Exito(_generar(100, desde: 200))]);
        await repoCon(r100).refrescarCatalogo();
        expect(r100.despuesDeId, [null, 'atractivo_0299']);
      },
    );

    test('un fallo en el primer lote no toca la caché ni el cursor', () async {
      final remoto = _RemotoPorLotes([
        const Fallo(ServicioNoDisponibleFailure()),
      ]);

      final r = await repoCon(remoto).refrescarCatalogo();

      expect((r as Fallo).failure, isA<ServicioNoDisponibleFailure>());
      expect(await entorno.filas(TablaAtractivo.tabla), isEmpty);
      expect(await entorno.metadatos.leerFecha(kClaveCursorCatalogo), isNull);
    });

    test(
      'guardar y desactivar propagan ConflictoFailure y no tocan la caché',
      () async {
        final remoto = _RemotoPorLotes([])
          ..respuestaGuardar = const Fallo(ConflictoFailure())
          ..respuestaDesactivar = const Fallo(ConflictoFailure());
        final repo = repoCon(remoto);

        final guardar = await repo.guardar(atractivoPrueba());
        final desactivar = await repo.desactivar(
          id: 'atractivo_uno',
          versionEsperada: 1,
        );

        expect((guardar as Fallo).failure, isA<ConflictoFailure>());
        expect((desactivar as Fallo).failure, isA<ConflictoFailure>());
        expect(await entorno.filas(TablaAtractivo.tabla), isEmpty);
      },
    );

    test('guardar con etiqueta ya usada por otro: gana el servidor', () async {
      // Decisión de diseño (hallazgo 6): antes devolvía AlmacenamientoFailure.
      await aplicar([atractivoPrueba(id: 'a_otro', etiquetaModelo: 'et')]);
      final repo = repoCon(_RemotoPorLotes([]));

      final r = await repo.guardar(
        atractivoPrueba(id: 'a_nuevo', etiquetaModelo: 'et'),
      );

      expect(r, isA<Exito<AtractivoTuristico>>());
      expect(
        (await entorno.atractivos.obtenerPorEtiqueta('et'))?.id,
        'a_nuevo',
      );
      expect(
        (await entorno.atractivos.obtenerPorId('a_otro'))?.etiquetaModelo,
        isNull,
      );
    });
  });
}
