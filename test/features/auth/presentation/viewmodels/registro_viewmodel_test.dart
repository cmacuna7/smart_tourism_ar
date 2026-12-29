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
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/registro_viewmodel.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/sesion_dependencias.dart';

import '../../../../fakes/datos_prueba.dart';
import '../../../../fakes/entorno_auth_fake.dart';

void main() {
  late EntornoAuthFake entorno;
  late ProviderContainer contenedor;

  setUp(() {
    entorno = EntornoAuthFake();
    contenedor = ProviderContainer(overrides: entorno.overrides);
    contenedor.listen(registroViewModelProvider, (_, _) {});
  });

  tearDown(() async {
    contenedor.dispose();
    await entorno.cerrar();
  });

  void stubRegistrar(Future<Resultado<Usuario>> Function() respuesta) {
    when(
      () => entorno.repo.registrar(
        nombre: any(named: 'nombre'),
        correo: any(named: 'correo'),
        contrasena: any(named: 'contrasena'),
      ),
    ).thenAnswer((_) => respuesta());
  }

  EstadoFormularioAuth leer() => contenedor.read(registroViewModelProvider);
  RegistroViewModel vm() => contenedor.read(registroViewModelProvider.notifier);
  Future<void> enviarValido() => vm().enviar(
    nombre: ' Ana ',
    correo: 'ana@correo.ec',
    contrasena: 'secreta123',
  );

  group('RegistroViewModel', () {
    test('éxito (RF-01-E01): recorta nombre y limpia el estado', () async {
      stubRegistrar(() async => Exito(usuarioPrueba()));

      await enviarValido();

      verify(
        () => entorno.repo.registrar(
          nombre: 'Ana',
          correo: 'ana@correo.ec',
          contrasena: 'secreta123',
        ),
      ).called(1);
      expect(leer(), const EstadoFormularioAuth());
    });

    test('correo ya registrado (RF-01-E02)', () async {
      stubRegistrar(() async => const Fallo(UsuarioYaExisteFailure()));

      await enviarValido();

      expect(leer().mensajeError, kErrorCorreoYaRegistrado);
    });

    test('sin conexión: mensaje de registro', () async {
      stubRegistrar(() async => const Fallo(SinConexionFailure()));

      await enviarValido();

      expect(leer().mensajeError, kErrorSinConexionRegistro);
    });

    test('datos inválidos: no llega al repositorio (RF-01-E03)', () async {
      await vm().enviar(nombre: '', correo: 'x', contrasena: 'corta');

      verifyNever(
        () => entorno.repo.registrar(
          nombre: any(named: 'nombre'),
          correo: any(named: 'correo'),
          contrasena: any(named: 'contrasena'),
        ),
      );
      expect(leer().mensajeError, kErrorDatosInvalidos);
    });

    test('doble envío: solo se registra una vez', () async {
      final espera = Completer<Resultado<Usuario>>();
      stubRegistrar(() => espera.future);

      final primero = enviarValido();
      final segundo = enviarValido();
      await Future<void>.delayed(Duration.zero);
      expect(leer().enviando, isTrue);
      espera.complete(Exito(usuarioPrueba()));
      await Future.wait([primero, segundo]);

      verify(
        () => entorno.repo.registrar(
          nombre: any(named: 'nombre'),
          correo: any(named: 'correo'),
          contrasena: any(named: 'contrasena'),
        ),
      ).called(1);
      expect(leer().enviando, isFalse);
    });

    test('un Error de programación (StateError) se propaga', () async {
      stubRegistrar(() async => throw StateError('bug'));

      await expectLater(enviarValido(), throwsStateError);
    });

    test(
      'éxito con sesión no reflejada: recrea sesionProvider (B-4)',
      () async {
        contenedor.listen(sesionProvider, (_, _) {});
        entorno.fallarSesion();
        await Future<void>.delayed(Duration.zero);
        stubRegistrar(() async {
          when(() => entorno.repo.usuarioActual).thenReturn(usuarioPrueba());
          return Exito(usuarioPrueba());
        });

        await enviarValido();

        expect(contenedor.read(sesionProvider), isA<SesionIniciada>());
      },
    );

    test('una excepción inesperada da el mensaje genérico', () async {
      stubRegistrar(() async => throw Exception('detalle interno'));

      await enviarValido();

      expect(leer().mensajeError, kErrorGenericoAuth);
    });
  });
}
