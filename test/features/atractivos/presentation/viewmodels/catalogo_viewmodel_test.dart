import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/value_objects/resumen_refresco.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/viewmodels/atractivos_dependencias.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/viewmodels/catalogo_viewmodel.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/viewmodels/estado_catalogo.dart';

import '../../../../fakes/atractivo_repository_fake.dart';
import '../../../../fakes/datos_prueba.dart';

void main() {
  late AtractivoRepositoryFake repo;
  late ProviderContainer contenedor;

  setUp(() {
    repo = AtractivoRepositoryFake(
      atractivos: [
        atractivoPrueba(id: 'basilica_voto', nombre: 'Basílica del Voto'),
        atractivoPrueba(id: 'panecillo', nombre: 'Virgen del Panecillo'),
        atractivoPrueba(id: 'mitad_mundo', nombre: 'Mitad del Mundo'),
      ],
    );
    contenedor = ProviderContainer(
      overrides: [atractivoRepositoryProvider.overrideWithValue(repo)],
    );
  });

  tearDown(() => contenedor.dispose());

  EstadoCatalogo estado() => contenedor.read(catalogoViewModelProvider);
  CatalogoViewModel vm() => contenedor.read(catalogoViewModelProvider.notifier);

  Future<void> abrir() async {
    contenedor.listen(catalogoViewModelProvider, (_, _) {});
    await pumpEventQueue();
  }

  CatalogoListo listo() => estado() as CatalogoListo;

  group('CatalogoViewModel', () {
    test('arranca cargando', () {
      contenedor.listen(catalogoViewModelProvider, (_, _) {});

      expect(estado(), isA<CatalogoCargando>());
    });

    test(
      'RF-02-E01: muestra SQLite y luego refresca desde el servidor',
      () async {
        await abrir();

        expect(listo().atractivos, hasLength(3));
        expect(listo().aviso, isNull);
        expect(repo.refrescos, 1);
      },
    );

    test('RF-02-E01: aplica al listado los cambios del refresco', () async {
      repo.efectoRefresco = () => repo.local = [
        ...repo.local,
        atractivoPrueba(id: 'nuevo_lugar', nombre: 'Lugar Nuevo'),
      ];

      await abrir();

      expect(listo().atractivos.map((a) => a.id), contains('nuevo_lugar'));
    });

    test('catálogo vacío sin búsqueda: lista vacía y sin aviso', () async {
      repo.local = [];

      await abrir();

      expect(listo().atractivos, isEmpty);
      expect(listo().hayBusqueda, isFalse);
    });

    test('RF-02-E02: sin conexión conserva la caché y avisa', () async {
      repo.alRefrescar = () async => const Fallo(SinConexionFailure());

      await abrir();

      expect(listo().atractivos, hasLength(3));
      expect(listo().aviso, AvisoCatalogo.sinConexion);
    });

    test('RF-02-E03: sin caché y sin conexión queda vacío con aviso', () async {
      repo
        ..local = []
        ..alRefrescar = () async => const Fallo(SinConexionFailure());

      await abrir();

      expect(listo().atractivos, isEmpty);
      expect(listo().aviso, AvisoCatalogo.sinConexion);
    });

    test(
      'RF-02-E07: timeout conserva la caché y avisa "no actualizado"',
      () async {
        repo.alRefrescar = () async => const Fallo(TiempoAgotadoFailure());

        await abrir();

        expect(listo().atractivos, hasLength(3));
        expect(listo().aviso, AvisoCatalogo.noActualizado);
      },
    );

    test(
      'una excepción inesperada al refrescar no rompe el catálogo',
      () async {
        repo.alRefrescar = () => throw Exception('fallo de red');

        await abrir();

        expect(listo().atractivos, hasLength(3));
        expect(listo().aviso, AvisoCatalogo.noActualizado);
      },
    );

    test('error de lectura local: estado de error y reintento', () async {
      repo.falloLectura = const AlmacenamientoFailure();
      await abrir();
      expect(estado(), isA<CatalogoConError>());

      repo.falloLectura = null;
      await vm().reintentar();
      await pumpEventQueue();

      expect(listo().atractivos, hasLength(3));
    });

    test('RF-02-E06: tras el refresco no aparecen los inactivos', () async {
      repo.efectoRefresco = () => repo.local = [
        for (final a in repo.local)
          a.id == 'panecillo'
              ? atractivoPrueba(
                  id: 'panecillo',
                  nombre: 'Virgen del Panecillo',
                  activo: false,
                  version: 2,
                )
              : a,
      ];

      await abrir();

      expect(listo().atractivos.map((a) => a.id), isNot(contains('panecillo')));
      expect(listo().atractivos, hasLength(2));
    });

    test(
      'RF-02-E05: busca por nombre sin distinguir tildes ni mayúsculas',
      () async {
        await abrir();

        await vm().buscar('BASILICA');

        expect(listo().atractivos.single.id, 'basilica_voto');
        expect(listo().texto, 'BASILICA');
        expect(listo().hayBusqueda, isTrue);
      },
    );

    test(
      'RF-02-E05: sin coincidencias la lista queda vacía con búsqueda',
      () async {
        await abrir();

        await vm().buscar('zzz');

        expect(listo().atractivos, isEmpty);
        expect(listo().hayBusqueda, isTrue);
      },
    );

    test('borrar la búsqueda restaura el listado completo', () async {
      await abrir();
      await vm().buscar('mitad');

      await vm().buscar('');

      expect(listo().atractivos, hasLength(3));
      expect(repo.textosBuscados.last, isNull);
    });

    test('una búsqueda solo con espacios no filtra', () async {
      await abrir();

      await vm().buscar('   ');

      expect(listo().atractivos, hasLength(3));
      expect(listo().hayBusqueda, isFalse);
    });

    test('pull-to-refresh: refresca de nuevo y limpia el aviso', () async {
      repo.alRefrescar = () async => const Fallo(SinConexionFailure());
      await abrir();
      expect(listo().aviso, AvisoCatalogo.sinConexion);

      repo.alRefrescar = () async => const Exito(
        ResumenRefresco(nuevos: 0, actualizados: 0, desactivados: 0),
      );
      await vm().refrescar();

      expect(repo.refrescos, 2);
      expect(listo().aviso, isNull);
    });

    test('conserva la búsqueda activa al refrescar', () async {
      await abrir();
      await vm().buscar('panecillo');

      await vm().refrescar();

      expect(listo().texto, 'panecillo');
      expect(listo().atractivos.single.id, 'panecillo');
    });

    test('desechar el ViewModel durante la carga no lanza', () async {
      final suscripcion = contenedor.listen(
        catalogoViewModelProvider,
        (_, _) {},
      );

      suscripcion.close();
      contenedor.dispose();

      await pumpEventQueue();
    });

    group('carreras', () {
      test(
        'M2: refrescos solapados comparten una sola llamada y un aviso',
        () async {
          final compuerta = Completer<Resultado<ResumenRefresco>>();
          repo.alRefrescar = () => compuerta.future;
          await abrir();
          expect(repo.refrescos, 1, reason: 'refresco inicial en vuelo');

          final primero = vm().refrescar();
          final segundo = vm().refrescar();
          expect(identical(primero, segundo), isTrue);
          compuerta.complete(const Fallo(SinConexionFailure()));
          await Future.wait([primero, segundo]);

          expect(repo.refrescos, 1);
          expect(listo().aviso, AvisoCatalogo.sinConexion);
        },
      );

      test('M2: terminado el refresco se puede iniciar otro', () async {
        await abrir();
        expect(repo.refrescos, 1);

        await vm().refrescar();

        expect(repo.refrescos, 2);
      });

      test('M2: un refresco que lanza libera la guarda', () async {
        repo.alRefrescar = () => throw Exception('red');
        await abrir();

        await vm().refrescar();

        expect(repo.refrescos, 2);
      });

      test('M3: búsqueda lenta y luego rápida: gana la segunda', () async {
        await abrir();
        final lenta = Completer<void>();
        repo.antesDeLeer = (texto) async {
          if (texto == 'panecillo') await lenta.future;
        };

        final primera = vm().buscar('panecillo');
        await vm().buscar('mitad');
        lenta.complete();
        await primera;

        expect(listo().texto, 'mitad');
        expect(listo().atractivos.single.id, 'mitad_mundo');
      });

      test(
        'M3: buscar durante un refresco conserva búsqueda y aviso',
        () async {
          final compuerta = Completer<Resultado<ResumenRefresco>>();
          repo.alRefrescar = () => compuerta.future;
          await abrir();

          await vm().buscar('panecillo');
          expect(listo().atractivos.single.id, 'panecillo');
          compuerta.complete(const Fallo(TiempoAgotadoFailure()));
          await pumpEventQueue();

          expect(listo().texto, 'panecillo');
          expect(listo().atractivos.single.id, 'panecillo');
          expect(listo().aviso, AvisoCatalogo.noActualizado);
        },
      );

      test(
        'M3: un refresco fallido tardío no pisa el aviso de uno correcto',
        () async {
          final tardio = Completer<Resultado<ResumenRefresco>>();
          repo.alRefrescar = () => tardio.future;
          await abrir();
          tardio.complete(const Fallo(SinConexionFailure()));
          await pumpEventQueue();
          expect(listo().aviso, AvisoCatalogo.sinConexion);

          repo.alRefrescar = () async => const Exito(
            ResumenRefresco(nuevos: 0, actualizados: 0, desactivados: 0),
          );
          await vm().refrescar();
          await pumpEventQueue();

          expect(listo().aviso, isNull);
        },
      );
    });
  });
}
