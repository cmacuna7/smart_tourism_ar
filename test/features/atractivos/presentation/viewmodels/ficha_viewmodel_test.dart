import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/viewmodels/atractivos_dependencias.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/viewmodels/estado_ficha.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/viewmodels/ficha_viewmodel.dart';

import '../../../../fakes/atractivo_repository_fake.dart';
import '../../../../fakes/datos_prueba.dart';

void main() {
  late AtractivoRepositoryFake repo;
  late ProviderContainer contenedor;

  setUp(() {
    repo = AtractivoRepositoryFake(
      atractivos: [
        atractivoPrueba(id: 'basilica_voto', nombre: 'Basílica del Voto'),
        atractivoPrueba(id: 'dado_de_baja', activo: false),
      ],
    );
    contenedor = ProviderContainer(
      overrides: [atractivoRepositoryProvider.overrideWithValue(repo)],
    );
  });

  tearDown(() => contenedor.dispose());

  Future<EstadoFicha> abrir(String id) async {
    contenedor.listen(fichaViewModelProvider(id), (_, _) {});
    await pumpEventQueue();
    return contenedor.read(fichaViewModelProvider(id));
  }

  group('FichaViewModel', () {
    test('arranca cargando', () {
      contenedor.listen(fichaViewModelProvider('basilica_voto'), (_, _) {});

      expect(
        contenedor.read(fichaViewModelProvider('basilica_voto')),
        isA<FichaCargando>(),
      );
    });

    test('RF-02-E04: carga la ficha desde la caché local', () async {
      final estado = await abrir('basilica_voto');

      expect(estado, isA<FichaLista>());
      expect((estado as FichaLista).atractivo.nombre, 'Basílica del Voto');
      expect(repo.refrescos, 0, reason: 'la ficha no depende de la red');
    });

    test('id inexistente: no encontrada', () async {
      expect(await abrir('no_existe'), isA<FichaNoEncontrada>());
    });

    test('atractivo inactivo (RF-02-E06): no encontrada', () async {
      expect(await abrir('dado_de_baja'), isA<FichaNoEncontrada>());
    });

    test(
      'id mal formado: no encontrada sin consultar el repositorio',
      () async {
        repo.falloLectura = const AlmacenamientoFailure();

        expect(await abrir('../etc/passwd'), isA<FichaNoEncontrada>());
        expect(await abrir('A'), isA<FichaNoEncontrada>());
      },
    );

    test('error de lectura: error recuperable y reintento', () async {
      repo.falloLectura = const AlmacenamientoFailure();
      expect(await abrir('basilica_voto'), isA<FichaConError>());

      repo.falloLectura = null;
      await contenedor
          .read(fichaViewModelProvider('basilica_voto').notifier)
          .reintentar();

      expect(
        contenedor.read(fichaViewModelProvider('basilica_voto')),
        isA<FichaLista>(),
      );
    });
  });
}
