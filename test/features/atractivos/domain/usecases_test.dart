import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/coordenada.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/usecases/listar_atractivos_cercanos.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/usecases/obtener_atractivo.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/usecases/obtener_catalogo.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/usecases/refrescar_catalogo.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/value_objects/atractivo_con_distancia.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/value_objects/filtro_catalogo.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/value_objects/resumen_refresco.dart';

import '../../../fakes/datos_prueba.dart';
import '../../../fakes/mocks.dart';

void main() {
  late AtractivoRepositoryMock repo;

  setUpAll(() => registerFallbackValue(const FiltroCatalogo()));
  setUp(() => repo = AtractivoRepositoryMock());

  test('ObtenerCatalogo delega el filtro al repositorio', () async {
    const filtro = FiltroCatalogo(texto: 'basílica');
    final lista = [atractivoPrueba()];
    when(() => repo.obtenerCatalogo(filtro: filtro))
        .thenAnswer((_) async => Exito(lista));

    final resultado = await ObtenerCatalogo(repo)(filtro: filtro);

    expect((resultado as Exito).valor, lista);
  });

  test('RefrescarCatalogo devuelve el resumen o el fallo', () async {
    const resumen = ResumenRefresco(
      nuevos: 1,
      actualizados: 2,
      desactivados: 0,
    );
    when(() => repo.refrescarCatalogo())
        .thenAnswer((_) async => const Exito(resumen));
    expect(((await RefrescarCatalogo(repo)()) as Exito).valor, resumen);

    when(() => repo.refrescarCatalogo())
        .thenAnswer((_) async => const Fallo(SinConexionFailure()));
    final fallo = await RefrescarCatalogo(repo)();
    expect((fallo as Fallo).failure, isA<SinConexionFailure>());
  });

  test('ObtenerAtractivo pide el id al repositorio', () async {
    when(() => repo.obtenerPorId('x'))
        .thenAnswer((_) async => const Fallo(NoEncontradoFailure()));
    final resultado = await ObtenerAtractivo(repo)('x');
    expect((resultado as Fallo).failure, isA<NoEncontradoFailure>());
  });

  group('ListarAtractivosCercanos', () {
    const origen = Coordenada(latitud: -0.2201, longitud: -78.5121);
    final cerca = atractivoPrueba(
      id: 'cerca',
      ubicacion: const Coordenada(latitud: -0.2208, longitud: -78.5137),
    );
    final media = atractivoPrueba(
      id: 'media',
      ubicacion: const Coordenada(latitud: -0.2289, longitud: -78.5186),
    );
    final lejos = atractivoPrueba(
      id: 'lejos',
      ubicacion: const Coordenada(latitud: -0.0022, longitud: -78.4558),
    );

    test('filtra por radio y ordena por distancia', () async {
      when(() => repo.obtenerCatalogo())
          .thenAnswer((_) async => Exito([lejos, media, cerca]));

      final resultado = await ListarAtractivosCercanos(repo)(origen: origen);

      final lista = (resultado as Exito<List<AtractivoConDistancia>>).valor;
      expect(lista.map((a) => a.atractivo.id), ['cerca', 'media']);
      expect(lista.first.distanciaMetros, lessThan(lista.last.distanciaMetros));
    });

    test('un radio mayor incluye los más lejanos', () async {
      when(() => repo.obtenerCatalogo())
          .thenAnswer((_) async => Exito([lejos, cerca]));
      final resultado = await ListarAtractivosCercanos(repo)(
        origen: origen,
        radioMetros: 50000,
      );
      expect(
        (resultado as Exito<List<AtractivoConDistancia>>).valor,
        hasLength(2),
      );
    });

    test('rechaza un radio no positivo', () async {
      final resultado = await ListarAtractivosCercanos(repo)(
        origen: origen,
        radioMetros: 0,
      );
      expect((resultado as Fallo).failure, isA<ValidacionFailure>());
      verifyNever(() => repo.obtenerCatalogo());
    });

    test('rechaza un radio no finito', () async {
      for (final radio in [double.nan, double.infinity]) {
        final resultado = await ListarAtractivosCercanos(repo)(
          origen: origen,
          radioMetros: radio,
        );
        expect((resultado as Fallo).failure, isA<ValidacionFailure>());
      }
      verifyNever(() => repo.obtenerCatalogo());
    });

    test('propaga el fallo del repositorio', () async {
      when(() => repo.obtenerCatalogo())
          .thenAnswer((_) async => const Fallo(AlmacenamientoFailure()));
      final resultado = await ListarAtractivosCercanos(repo)(origen: origen);
      expect((resultado as Fallo).failure, isA<AlmacenamientoFailure>());
    });
  });
}
