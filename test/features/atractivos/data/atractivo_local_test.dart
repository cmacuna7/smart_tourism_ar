import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/features/atractivos/data/datasources/local/metadatos_sync_local_datasource.dart';
import 'package:smart_tourism_ar/features/atractivos/data/models/atractivo_model.dart';
import 'package:smart_tourism_ar/features/atractivos/data/models/contenido_ar_model.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/contenido_ar.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/imagen_atractivo.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/value_objects/filtro_catalogo.dart';
import 'package:sqflite/sqflite.dart';

import '../../../fakes/datos_prueba.dart';
import '../../../fakes/entorno_bd.dart';

final _t0 = DateTime.utc(2026, 11);

void main() {
  late EntornoBd entorno;

  setUp(() async => entorno = await EntornoBd.crear(atractivos: []));
  tearDown(() => entorno.cerrar());

  Future<void> aplicar(List<AtractivoTuristico> lote, {DateTime? cursor}) =>
      entorno.atractivos.aplicarLote(
        lote,
        sincronizadoUtc: kAhoraPrueba,
        cursorUtc: cursor,
      );

  group('modelos', () {
    test('AtractivoModel hace ida y vuelta con imágenes y contenido AR', () {
      final original = atractivoPrueba();
      final fila = AtractivoModel.aMap(original, sincronizadoUtc: kAhoraPrueba);
      final vuelta = AtractivoModel.deMap(
        fila,
        AtractivoModel.imagenesAMaps(original),
      );

      expect(vuelta.id, original.id);
      expect(vuelta.categoria, CategoriaAtractivo.sitioHistorico);
      expect(vuelta.ubicacion, original.ubicacion);
      expect(vuelta.imagenes, hasLength(2));
      expect(
        vuelta.imagenes.first.rutaAsset,
        original.imagenes.first.rutaAsset,
      );
      expect(vuelta.imagenes.last.url, 'https://ejemplo.ec/atractivo_uno.jpg');
      expect(vuelta.contenidoAr?.datosClave, ['Dato 1', 'Dato 2']);
      expect(vuelta.activo, isTrue);
      expect(vuelta.fechaActualizacionUtc, original.fechaActualizacionUtc);
      expect(fila[TablaAtractivo.activo], 1);
    });

    test('ContenidoArModel: nulo, con modelo 3D y JSON inválido', () {
      expect(ContenidoArModel.aJson(null), isNull);
      expect(ContenidoArModel.deJson(null), isNull);
      final json = ContenidoArModel.aJson(
        ContenidoAr(
          titulo: 'T',
          datosClave: ['a'],
          modelo3dUrl: 'https://x.ec/m.glb',
        ),
      );
      expect(ContenidoArModel.deJson(json)?.modelo3dUrl, 'https://x.ec/m.glb');
      expect(() => ContenidoArModel.deJson('[]'), throwsFormatException);
      expect(
        () => ContenidoArModel.deJson('{"titulo": 1}'),
        throwsFormatException,
      );
    });
  });

  group('lectura', () {
    setUp(() async {
      await aplicar([
        atractivoPrueba(id: 'basilica', nombre: 'Basílica'),
        atractivoPrueba(id: 'compania', nombre: 'compañía de Jesús'),
        atractivoPrueba(id: 'panecillo', nombre: 'Panecillo 100%_x'),
        atractivoPrueba(id: 'inactivo', nombre: 'Antiguo', activo: false),
      ]);
    });

    test('lista solo activos, ordenados sin distinguir mayúsculas', () async {
      final lista = await entorno.atractivos.obtenerCatalogo(
        const FiltroCatalogo(),
      );
      expect(lista.map((a) => a.id), ['basilica', 'compania', 'panecillo']);
    });

    test('puede incluir los inactivos', () async {
      final lista = await entorno.atractivos.obtenerCatalogo(
        const FiltroCatalogo(soloActivos: false),
      );
      expect(lista.map((a) => a.id), contains('inactivo'));
    });

    // LIKE de SQLite solo ignora mayúsculas en ASCII (limitación conocida).
    test('filtra por texto sin distinguir mayúsculas ASCII', () async {
      final lista = await entorno.atractivos.obtenerCatalogo(
        const FiltroCatalogo(texto: 'BAS'),
      );
      expect(lista.map((a) => a.id), ['basilica']);
    });

    test('los comodines de LIKE se tratan como texto literal', () async {
      final porcentaje = await entorno.atractivos.obtenerCatalogo(
        const FiltroCatalogo(texto: '100%_x'),
      );
      final solo = await entorno.atractivos.obtenerCatalogo(
        const FiltroCatalogo(texto: '%'),
      );
      expect(porcentaje.map((a) => a.id), ['panecillo']);
      expect(solo.map((a) => a.id), ['panecillo']);
    });

    test('una entrada con SQL malicioso no altera la consulta', () async {
      final lista = await entorno.atractivos.obtenerCatalogo(
        const FiltroCatalogo(texto: "'; DROP TABLE atractivo; --"),
      );
      expect(lista, isEmpty);
      expect(await entorno.filas(TablaAtractivo.tabla), hasLength(4));
    });

    test('filtra por categoría', () async {
      final lista = await entorno.atractivos.obtenerCatalogo(
        const FiltroCatalogo(categoria: CategoriaAtractivo.museo),
      );
      expect(lista, isEmpty);
    });

    test('obtiene por id y por etiqueta, con sus imágenes ordenadas', () async {
      final porId = await entorno.atractivos.obtenerPorId('basilica');
      final porEtiqueta = await entorno.atractivos.obtenerPorEtiqueta(
        'compania',
      );
      expect(porId?.imagenes.map((i) => i.orden), [0, 1]);
      expect(porEtiqueta?.id, 'compania');
      expect(await entorno.atractivos.obtenerPorId('x'), isNull);
      expect(await entorno.atractivos.obtenerPorEtiqueta('x'), isNull);
    });
  });

  group('aplicarLote (upsert por versión)', () {
    test('inserta nuevos y cuenta el resumen', () async {
      final resumen = await entorno.atractivos.aplicarLote([
        atractivoPrueba(id: 'uno'),
        atractivoPrueba(id: 'dos', activo: false),
      ], sincronizadoUtc: kAhoraPrueba);
      expect(
        (resumen.nuevos, resumen.actualizados, resumen.desactivados),
        (1, 0, 1),
      );
    });

    test('actualiza con versión mayor y reemplaza las imágenes', () async {
      await aplicar([atractivoPrueba(id: 'uno')]);
      final resumen = await entorno.atractivos.aplicarLote([
        atractivoPrueba(
          id: 'uno',
          version: 2,
          nombre: 'Nuevo nombre',
          imagenes: [ImagenAtractivo(orden: 0, rutaAsset: 'otra.jpg')],
        ),
      ], sincronizadoUtc: kAhoraPrueba);

      expect(resumen.actualizados, 1);
      final a = (await entorno.atractivos.obtenerPorId('uno'))!;
      expect(a.nombre, 'Nuevo nombre');
      expect(a.version, 2);
      expect(a.imagenes.single.rutaAsset, 'otra.jpg');
    });

    test('ignora versiones anteriores y duplicados exactos', () async {
      await aplicar([atractivoPrueba(id: 'uno', version: 3, nombre: 'V3')]);
      final resumen = await entorno.atractivos.aplicarLote([
        atractivoPrueba(id: 'uno', version: 2, nombre: 'V2'),
        atractivoPrueba(id: 'uno', version: 3, nombre: 'V3 repetida'),
      ], sincronizadoUtc: kAhoraPrueba);

      expect(
        (resumen.nuevos, resumen.actualizados, resumen.desactivados),
        (0, 0, 0),
      );
      expect((await entorno.atractivos.obtenerPorId('uno'))!.nombre, 'V3');
    });

    test('la misma versión con otra fecha se aplica', () async {
      await aplicar([atractivoPrueba(id: 'uno', fecha: _t0)]);
      final resumen = await entorno.atractivos.aplicarLote([
        atractivoPrueba(
          id: 'uno',
          fecha: _t0.add(const Duration(minutes: 1)),
          nombre: 'Rev',
        ),
      ], sincronizadoUtc: kAhoraPrueba);
      expect(resumen.actualizados, 1);
    });

    test('la baja lógica marca activo=0 sin borrar la fila', () async {
      await aplicar([atractivoPrueba(id: 'uno')]);
      final resumen = await entorno.atractivos.aplicarLote([
        atractivoPrueba(id: 'uno', version: 2, activo: false),
      ], sincronizadoUtc: kAhoraPrueba);
      expect(resumen.desactivados, 1);
      expect(await entorno.filas(TablaAtractivo.tabla), hasLength(1));
      expect(
        await entorno.atractivos.obtenerCatalogo(const FiltroCatalogo()),
        isEmpty,
      );
    });

    test(
      'actualizar un atractivo no borra visitas ni favoritos (sin REPLACE)',
      () async {
        await aplicar([atractivoPrueba()]);
        await entorno.visitas.registrar(
          visitaPrueba(),
          ventanaDesdeUtc: kAhoraPrueba,
        );
        await entorno.favoritos.marcar(favoritoPrueba());

        await aplicar([atractivoPrueba(version: 2)]);

        expect(await entorno.filas(TablaVisita.tabla), hasLength(1));
        expect(await entorno.filas(TablaFavorito.tabla), hasLength(1));
      },
    );

    test(
      'un lote que viola UNIQUE se revierte completo, cursor incluido',
      () async {
        await aplicar([atractivoPrueba(id: 'uno', etiquetaModelo: 'et')]);
        await expectLater(
          aplicar([
            atractivoPrueba(id: 'dos'),
            // Decisión de diseño (hallazgo 6): la etiqueta repetida ya no
            // falla (gana el servidor); la UNIQUE se provoca con `orden`
            // repetido en las imágenes.
            atractivoPrueba(
              id: 'tres',
              imagenes: [
                ImagenAtractivo(orden: 0, rutaAsset: 'assets/a.jpg'),
                ImagenAtractivo(orden: 0, rutaAsset: 'assets/b.jpg'),
              ],
            ),
          ], cursor: _t0),
          throwsA(isA<DatabaseException>()),
        );

        expect(await entorno.filas(TablaAtractivo.tabla), hasLength(1));
        expect(await entorno.metadatos.leerFecha(kClaveCursorCatalogo), isNull);
      },
    );
  });

  group('cursor del catálogo', () {
    test('avanza con el lote y nunca retrocede', () async {
      await aplicar([atractivoPrueba(id: 'uno')], cursor: _t0);
      expect(await entorno.metadatos.leerFecha(kClaveCursorCatalogo), _t0);

      await aplicar([
        atractivoPrueba(id: 'dos'),
      ], cursor: _t0.add(const Duration(hours: 1)));
      await aplicar([atractivoPrueba(id: 'tres')], cursor: _t0);
      expect(
        await entorno.metadatos.leerFecha(kClaveCursorCatalogo),
        _t0.add(const Duration(hours: 1)),
      );
    });

    test('sin cursor guardado devuelve null', () async {
      expect(await entorno.metadatos.leerFecha('otra_clave'), isNull);
    });
  });
}
