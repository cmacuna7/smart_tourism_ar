import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/estado_sesion.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/sesion_dependencias.dart';

import '../../../../fakes/datos_prueba.dart';
import '../../../../fakes/entorno_auth_fake.dart';

void main() {
  late EntornoAuthFake entorno;
  late ProviderContainer contenedor;

  ProviderContainer crear({bool conUsuarioActual = false}) {
    entorno = EntornoAuthFake(
      usuarioActual: conUsuarioActual ? usuarioPrueba() : null,
    );
    contenedor = ProviderContainer(overrides: entorno.overrides);
    addTearDown(() async {
      contenedor.dispose();
      await entorno.cerrar();
    });
    return contenedor;
  }

  group('sesionProvider (fuente única de la sesión)', () {
    test('arranca en "cargando" mientras no hay ni usuario ni emisión', () {
      final c = crear();

      expect(c.read(sesionProvider), isA<SesionCargando>());
    });

    test('emitir null pasa a SinSesion', () async {
      final c = crear();
      c.listen(sesionProvider, (_, _) {});

      entorno.emitir(null);
      await Future<void>.delayed(Duration.zero);

      expect(c.read(sesionProvider), isA<SinSesion>());
    });

    test('emitir un usuario pasa a SesionIniciada con ese usuario', () async {
      final c = crear();
      c.listen(sesionProvider, (_, _) {});
      final usuario = usuarioPrueba(id: 'u9');

      entorno.emitir(usuario);
      await Future<void>.delayed(Duration.zero);

      final estado = c.read(sesionProvider);
      expect(estado, isA<SesionIniciada>());
      expect((estado as SesionIniciada).usuario.id, 'u9');
    });

    test('un cierre posterior vuelve a SinSesion', () async {
      final c = crear();
      c.listen(sesionProvider, (_, _) {});
      entorno.emitir(usuarioPrueba());
      await Future<void>.delayed(Duration.zero);

      entorno.emitir(null);
      await Future<void>.delayed(Duration.zero);

      expect(c.read(sesionProvider), isA<SinSesion>());
    });

    test(
      'suscriptor tardío: parte del usuario actual del repositorio (H16)',
      () {
        final c = crear(conUsuarioActual: true);

        final estado = c.read(sesionProvider);

        expect(estado, isA<SesionIniciada>());
      },
    );

    test('varios consumidores comparten una única suscripción', () async {
      final c = crear();
      c.listen(sesionProvider, (_, _) {});
      c.listen(sesionProvider, (_, _) {});
      c.read(sesionProvider);

      verify(() => entorno.repo.observarSesion()).called(1);
    });

    test('un error del stream deniega por defecto (SinSesion)', () async {
      entorno = EntornoAuthFake();
      final falla = StreamController<Null>();
      when(() => entorno.repo.observarSesion())
          .thenAnswer((_) => falla.stream.map((_) => null));
      final c = ProviderContainer(overrides: entorno.overrides);
      addTearDown(() async {
        c.dispose();
        await falla.close();
        await entorno.cerrar();
      });
      c.listen(sesionProvider, (_, _) {});

      falla.addError(StateError('fallo interno'));
      await Future<void>.delayed(Duration.zero);

      expect(c.read(sesionProvider), isA<SinSesion>());
    });
  });
}
