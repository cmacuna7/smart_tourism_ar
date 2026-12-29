import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/auth/domain/entities/usuario.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/estado_formulario_auth.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/estado_sesion.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/inicio_sesion_viewmodel.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/sesion_dependencias.dart';

import '../../../../fakes/datos_prueba.dart';
import '../../../../fakes/entorno_auth_fake.dart';

void main() {
  late EntornoAuthFake entorno;
  late ProviderContainer contenedor;

  setUp(() {
    entorno = EntornoAuthFake();
    contenedor = ProviderContainer(overrides: entorno.overrides);
    contenedor.listen(inicioSesionViewModelProvider, (_, _) {});
  });

  tearDown(() async {
    contenedor.dispose();
    await entorno.cerrar();
  });

  void stubIniciar(Future<Resultado<Usuario>> Function() respuesta) {
    when(
      () => entorno.repo.iniciarSesion(
        correo: any(named: 'correo'),
        contrasena: any(named: 'contrasena'),
      ),
    ).thenAnswer((_) => respuesta());
  }

  EstadoFormularioAuth leer() => contenedor.read(inicioSesionViewModelProvider);
  InicioSesionViewModel vm() =>
      contenedor.read(inicioSesionViewModelProvider.notifier);

  group('InicioSesionViewModel', () {
    test('estado inicial: sin envío ni error', () {
      expect(leer(), const EstadoFormularioAuth());
    });

    test(
      'éxito (RF-01-E04): llama al repositorio y limpia el estado',
      () async {
        stubIniciar(() async => Exito(usuarioPrueba()));

        await vm().enviar(correo: ' ana@correo.ec ', contrasena: 'secreta123');

        verify(
          () => entorno.repo.iniciarSesion(
            correo: 'ana@correo.ec',
            contrasena: 'secreta123',
          ),
        ).called(1);
        expect(leer(), const EstadoFormularioAuth());
      },
    );

    test('credenciales inválidas: mensaje único (RF-01-E05)', () async {
      stubIniciar(() async => const Fallo(CredencialesInvalidasFailure()));

      await vm().enviar(correo: 'ana@correo.ec', contrasena: 'mala');

      expect(leer().enviando, isFalse);
      expect(leer().mensajeError, kErrorCredencialesInvalidas);
    });

    test('sin conexión: mensaje de primer inicio (RF-01-E06)', () async {
      stubIniciar(() async => const Fallo(SinConexionFailure()));

      await vm().enviar(correo: 'ana@correo.ec', contrasena: 'secreta123');

      expect(leer().mensajeError, kErrorSinConexionLogin);
    });

    test('datos inválidos: no llega al repositorio (RF-01-E03)', () async {
      await vm().enviar(correo: 'no-es-correo', contrasena: '');

      verifyNever(
        () => entorno.repo.iniciarSesion(
          correo: any(named: 'correo'),
          contrasena: any(named: 'contrasena'),
        ),
      );
      expect(leer().mensajeError, kErrorDatosInvalidos);
    });

    test('durante el envío expone enviando = true', () async {
      final espera = Completer<Resultado<Usuario>>();
      stubIniciar(() => espera.future);

      final envio = vm().enviar(
        correo: 'ana@correo.ec',
        contrasena: 'x1234567',
      );
      await Future<void>.delayed(Duration.zero);
      expect(leer().enviando, isTrue);

      espera.complete(Exito(usuarioPrueba()));
      await envio;
      expect(leer().enviando, isFalse);
    });

    test(
      'doble envío: el segundo se ignora mientras hay uno en curso',
      () async {
        final espera = Completer<Resultado<Usuario>>();
        stubIniciar(() => espera.future);

        final primero = vm().enviar(
          correo: 'ana@correo.ec',
          contrasena: 'x1234567',
        );
        final segundo = vm().enviar(
          correo: 'ana@correo.ec',
          contrasena: 'x1234567',
        );
        espera.complete(Exito(usuarioPrueba()));
        await Future.wait([primero, segundo]);

        verify(
          () => entorno.repo.iniciarSesion(
            correo: any(named: 'correo'),
            contrasena: any(named: 'contrasena'),
          ),
        ).called(1);
      },
    );

    test('tras un fallo se puede reintentar y el error se limpia', () async {
      stubIniciar(() async => const Fallo(CredencialesInvalidasFailure()));
      await vm().enviar(correo: 'ana@correo.ec', contrasena: 'mala');
      stubIniciar(() async => Exito(usuarioPrueba()));

      await vm().enviar(correo: 'ana@correo.ec', contrasena: 'buena1234');

      expect(leer(), const EstadoFormularioAuth());
    });

    test(
      'una excepción inesperada da el mensaje genérico, sin detalles',
      () async {
        stubIniciar(() async => throw Exception('ana@correo.ec secreta123'));

        await vm().enviar(correo: 'ana@correo.ec', contrasena: 'secreta123');

        expect(leer().mensajeError, kErrorGenericoAuth);
        expect(leer().mensajeError, isNot(contains('ana@')));
      },
    );

    test(
      'un Error de programación (StateError) se propaga, no se oculta',
      () async {
        stubIniciar(() async => throw StateError('bug'));

        await expectLater(
          vm().enviar(correo: 'ana@correo.ec', contrasena: 'secreta123'),
          throwsStateError,
        );
      },
    );

    test(
      'éxito con sesión no reflejada: recrea sesionProvider (B-4)',
      () async {
        // El stream de sesión falló: el provider quedó en SinSesion.
        contenedor.listen(sesionProvider, (_, _) {});
        entorno.fallarSesion();
        await Future<void>.delayed(Duration.zero);
        expect(contenedor.read(sesionProvider), isA<SinSesion>());
        stubIniciar(() async {
          when(() => entorno.repo.usuarioActual).thenReturn(usuarioPrueba());
          return Exito(usuarioPrueba());
        });

        await vm().enviar(correo: 'ana@correo.ec', contrasena: 'secreta123');

        expect(contenedor.read(sesionProvider), isA<SesionIniciada>());
      },
    );

    test('si el ViewModel se libera durante el envío no lanza', () async {
      final espera = Completer<Resultado<Usuario>>();
      stubIniciar(() => espera.future);
      final envio = vm().enviar(
        correo: 'ana@correo.ec',
        contrasena: 'x1234567',
      );
      await Future<void>.delayed(Duration.zero);

      contenedor.dispose();
      espera.complete(Exito(usuarioPrueba()));

      await expectLater(envio, completes);
    });
  });
}
