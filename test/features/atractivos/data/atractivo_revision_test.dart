// Hallazgos de revisión de la fase 1 sobre la caché del catálogo: etiqueta del
// modelo (gana el servidor), lectura de imágenes acotada, resumen del lote,
// límites del refresco y búsqueda por nombre sin distinguir tildes.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/atractivos/data/datasources/local/metadatos_sync_local_datasource.dart';
import 'package:smart_tourism_ar/features/atractivos/data/datasources/remote/atractivo_remote_datasource.dart';
import 'package:smart_tourism_ar/features/atractivos/data/repositories/atractivo_repository_impl.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/imagen_atractivo.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/value_objects/filtro_catalogo.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/value_objects/resumen_refresco.dart';

import '../../../fakes/datos_prueba.dart';
import '../../../fakes/entorno_bd.dart';
import '../../../fakes/reloj_fijo.dart';

/// Servidor que fabrica el lote con [generar] y cuenta las peticiones.
class _RemotoGenerado implements AtractivoRemoteDataSource {
  _RemotoGenerado(this.generar);

  final List<AtractivoTuristico> Function(int peticion, String? despuesDeId)
  generar;
  int peticiones = 0;

  @override
  Future<Resultado<List<AtractivoTuristico>>> obtenerLote({
    DateTime? desdeUtc,
    CursorCatalogo? despuesDe,
    int limite = kTamanoLoteCatalogo,
  }) async => Exito(generar(peticiones++, despuesDe?.id));

  @override
  Future<Resultado<AtractivoTuristico>> guardar(AtractivoTuristico a) async =>
      Exito(a);

  @override
  Future<Resultado<AtractivoTuristico>> desactivar({
    required String id,
    required int versionEsperada,
  }) async => Exito(atractivoPrueba(id: id));
}

void main() {
  late EntornoBd entorno;

  setUp(() async => entorno = await EntornoBd.crear(atractivos: []));
  tearDown(() => entorno.cerrar());

  Future<ResumenRefresco> aplicar(
    List<AtractivoTuristico> lote, {
    DateTime? cursor,
  }) => entorno.atractivos.aplicarLote(
    lote,
    sincronizadoUtc: kAhoraPrueba,
    cursorUtc: cursor,
  );

  Future<String?> etiquetaDe(String id) async =>
      (await entorno.atractivos.obtenerPorId(id))?.etiquetaModelo;

  group('etiqueta_modelo: gana el servidor', () {
    test('B con la etiqueta de A y A sin etiqueta: queda B y avanza el '
        'cursor', () async {
      await aplicar([atractivoPrueba(id: 'atractivo_a', etiquetaModelo: 'x')]);
      final cursor = DateTime.utc(2027);

      await aplicar([
        atractivoPrueba(id: 'atractivo_b', etiquetaModelo: 'x'),
        atractivoPrueba(
          id: 'atractivo_a',
          version: 2,
          fecha: DateTime.utc(2026, 12),
        ).sinEtiqueta(),
      ], cursor: cursor);

      expect(await etiquetaDe('atractivo_b'), 'x');
      expect(await etiquetaDe('atractivo_a'), isNull);
      expect(await entorno.metadatos.leerFecha(kClaveCursorCatalogo), cursor);
    });

    test('la etiqueta se reasigna aunque A no vuelva en el lote', () async {
      await aplicar([atractivoPrueba(id: 'atractivo_a', etiquetaModelo: 'x')]);

      await aplicar([atractivoPrueba(id: 'atractivo_b', etiquetaModelo: 'x')]);

      expect(await etiquetaDe('atractivo_b'), 'x');
      expect(await etiquetaDe('atractivo_a'), isNull);
    });

    test('un documento obsoleto no le quita la etiqueta a nadie', () async {
      await aplicar([atractivoPrueba(id: 'atractivo_a', etiquetaModelo: 'x')]);
      await aplicar([
        atractivoPrueba(id: 'atractivo_b', etiquetaModelo: 'y', version: 5),
      ]);

      await aplicar([
        atractivoPrueba(id: 'atractivo_b', etiquetaModelo: 'x', version: 2),
      ]);

      expect(await etiquetaDe('atractivo_a'), 'x');
      expect(await etiquetaDe('atractivo_b'), 'y');
    });

    test('actualizar con la misma etiqueta propia no la pierde', () async {
      await aplicar([atractivoPrueba(id: 'atractivo_a', etiquetaModelo: 'x')]);

      await aplicar([
        atractivoPrueba(id: 'atractivo_a', etiquetaModelo: 'x', version: 2),
      ]);

      expect(await etiquetaDe('atractivo_a'), 'x');
    });
  });

  group('imágenes de la lectura', () {
    test('más de 900 atractivos: todas las imágenes, en orden', () async {
      final lote = [
        for (var i = 0; i < 950; i++)
          atractivoPrueba(
            id: 'atractivo_${i.toString().padLeft(4, '0')}',
            nombre: 'Lugar ${i.toString().padLeft(4, '0')}',
            imagenes: [
              ImagenAtractivo(orden: 0, rutaAsset: 'assets/$i-0.jpg'),
              ImagenAtractivo(orden: 1, rutaAsset: 'assets/$i-1.jpg'),
            ],
          ),
      ];
      await aplicar(lote);

      final catalogo = await entorno.atractivos.obtenerCatalogo(
        const FiltroCatalogo(),
      );

      expect(catalogo, hasLength(950));
      for (final (i, atractivo) in catalogo.indexed) {
        expect(atractivo.imagenes.map((m) => m.rutaAsset), [
          'assets/$i-0.jpg',
          'assets/$i-1.jpg',
        ], reason: atractivo.id);
      }
    });

    test('un resultado parcial solo trae las imágenes de sus filas', () async {
      await aplicar([
        atractivoPrueba(id: 'atractivo_a'),
        atractivoPrueba(id: 'atractivo_b', nombre: 'Otro'),
      ]);

      final lista = await entorno.atractivos.obtenerCatalogo(
        const FiltroCatalogo(texto: 'otro'),
      );

      expect(lista.single.imagenes, hasLength(2));
      expect(lista.single.imagenes.first.rutaAsset, contains('atractivo_b'));
    });
  });

  group('resumen del lote', () {
    test(
      'un atractivo que ya estaba inactivo no cuenta como desactivado',
      () async {
        await aplicar([atractivoPrueba(id: 'atractivo_a', activo: false)]);

        final resumen = await aplicar([
          atractivoPrueba(id: 'atractivo_a', activo: false, version: 2),
        ]);

        expect(resumen.desactivados, 0);
        expect(resumen.actualizados, 1);
      },
    );

    test('pasar de activo a inactivo sí cuenta como desactivado', () async {
      await aplicar([atractivoPrueba(id: 'atractivo_a')]);

      final resumen = await aplicar([
        atractivoPrueba(id: 'atractivo_a', activo: false, version: 2),
      ]);

      expect(resumen.desactivados, 1);
      expect(resumen.actualizados, 0);
    });
  });

  group('refresco acotado', () {
    AtractivoRepositoryImpl repoCon(_RemotoGenerado remoto) =>
        AtractivoRepositoryImpl(
          entorno.atractivos,
          entorno.metadatos,
          remoto,
          RelojFijo(),
        );

    List<AtractivoTuristico> lote(int desde) => [
      for (var i = desde; i < desde + kTamanoLoteCatalogo; i++)
        atractivoPrueba(
          id: 'atractivo_${i.toString().padLeft(6, '0')}',
          nombre: 'Lugar $i',
        ),
    ];

    test(
      'un servidor que nunca termina se corta en el tope de lotes',
      () async {
        final remoto = _RemotoGenerado(
          (peticion, _) => lote(peticion * kTamanoLoteCatalogo),
        );

        final r = await repoCon(remoto).refrescarCatalogo();

        expect(r, isA<Exito<ResumenRefresco>>());
        expect(remoto.peticiones, kMaxLotesPorRefresco);
      },
    );

    test('si el último id no avanza, corta en vez de repetir', () async {
      final remoto = _RemotoGenerado((_, _) => lote(0));

      final r = await repoCon(remoto).refrescarCatalogo();

      expect(r, isA<Exito<ResumenRefresco>>());
      expect(remoto.peticiones, 2);
    });
  });

  group('búsqueda por nombre sin distinguir tildes ni mayúsculas', () {
    setUp(() async {
      await aplicar([
        atractivoPrueba(id: 'atractivo_a', nombre: 'Ñaupa Pukara'),
        atractivoPrueba(id: 'atractivo_b', nombre: 'Éxito del Panecillo'),
        atractivoPrueba(id: 'atractivo_c', nombre: 'Basílica del Voto'),
        atractivoPrueba(id: 'atractivo_d', nombre: 'Niño y la luna'),
      ]);
    });

    Future<List<String>> buscar(String texto) async =>
        (await entorno.atractivos.obtenerCatalogo(FiltroCatalogo(texto: texto)))
            .map((a) => a.id)
            .toList();

    test('ñaupa y ÑAUPA encuentran Ñaupa', () async {
      expect(await buscar('ñaupa'), ['atractivo_a']);
      expect(await buscar('ÑAUPA'), ['atractivo_a']);
    });

    test('exito y éxito encuentran Éxito', () async {
      expect(await buscar('exito'), ['atractivo_b']);
      expect(await buscar('éxito'), ['atractivo_b']);
      expect(await buscar('EXITO'), ['atractivo_b']);
    });

    test('basilica encuentra Basílica; ñ y n se pliegan', () async {
      expect(await buscar('basilica'), ['atractivo_c']);
      expect(await buscar('nino'), ['atractivo_d']);
      expect(await buscar('naupa'), ['atractivo_a']);
    });

    test('el texto sigue tratándose como literal', () async {
      expect(await buscar('%'), isEmpty);
      expect(await buscar("'; DROP TABLE atractivo; --"), isEmpty);
      expect(await entorno.filas(TablaAtractivo.tabla), hasLength(4));
    });
  });
}

extension on AtractivoTuristico {
  AtractivoTuristico sinEtiqueta() => AtractivoTuristico(
    id: id,
    nombre: nombre,
    descripcionHistorica: descripcionHistorica,
    descripcionCultural: descripcionCultural,
    categoria: categoria,
    ubicacion: ubicacion,
    imagenes: imagenes,
    textoNarracion: textoNarracion,
    idioma: idioma,
    activo: activo,
    version: version,
    fechaActualizacionUtc: fechaActualizacionUtc,
  );
}
