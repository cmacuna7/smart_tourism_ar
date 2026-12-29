import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';
import 'package:smart_tourism_ar/features/auth/domain/entities/usuario.dart';
import 'package:smart_tourism_ar/features/auth/presentation/pages/registro_page.dart';

import '../../../../fakes/datos_prueba.dart';
import '../../../../fakes/entorno_auth_fake.dart';

void main() {
  late EntornoAuthFake entorno;

  setUp(() => entorno = EntornoAuthFake());
  tearDown(() => entorno.cerrar());

  Future<void> montar(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      envolverEnApp(const RegistroPage(), overrides: entorno.overrides),
    );
  }

  Finder campo(String etiqueta) => find.widgetWithText(TextFormField, etiqueta);

  Future<void> llenar(
    WidgetTester tester, {
    String nombre = 'Ana',
    String correo = 'ana@correo.ec',
    String clave = 'secreta123',
    String confirmacion = 'secreta123',
  }) async {
    await tester.enterText(campo(kEtiquetaNombre), nombre);
    await tester.enterText(campo(kEtiquetaCorreo), correo);
    await tester.enterText(campo(kEtiquetaContrasena), clave);
    await tester.enterText(campo(kEtiquetaConfirmarContrasena), confirmacion);
  }

  void stubRegistrar(Future<Resultado<Usuario>> Function() respuesta) {
    when(
      () => entorno.repo.registrar(
        nombre: any(named: 'nombre'),
        correo: any(named: 'correo'),
        contrasena: any(named: 'contrasena'),
      ),
    ).thenAnswer((_) => respuesta());
  }

  final botonCrear = find.widgetWithText(FilledButton, kBotonRegistrarse);

  void verificarSinRegistro() => verifyNever(
    () => entorno.repo.registrar(
      nombre: any(named: 'nombre'),
      correo: any(named: 'correo'),
      contrasena: any(named: 'contrasena'),
    ),
  );

  group('RegistroPage', () {
    testWidgets('muestra los cuatro campos y el botón', (tester) async {
      await montar(tester);

      expect(find.text(kTituloRegistro), findsOneWidget);
      for (final etiqueta in [
        kEtiquetaNombre,
        kEtiquetaCorreo,
        kEtiquetaContrasena,
        kEtiquetaConfirmarContrasena,
      ]) {
        expect(campo(etiqueta), findsOneWidget, reason: etiqueta);
      }
      expect(botonCrear, findsOneWidget);
    });

    testWidgets(
      'datos inválidos: errores junto a cada campo y sin llamada (RF-01-E03)',
      (tester) async {
        await montar(tester);
        await llenar(
          tester,
          nombre: '  ',
          correo: 'correo-malo',
          clave: 'corta',
          confirmacion: '',
        );

        await tester.tap(botonCrear);
        await tester.pump();

        expect(find.text('El nombre es obligatorio'), findsOneWidget);
        expect(find.text('Correo no válido'), findsOneWidget);
        expect(
          find.text('La contraseña requiere al menos 8 caracteres'),
          findsOneWidget,
        );
        expect(find.text(kErrorConfirmacionVacia), findsOneWidget);
        verificarSinRegistro();
      },
    );

    testWidgets('confirmación distinta: error y sin llamada', (tester) async {
      await montar(tester);
      await llenar(tester, confirmacion: 'otra-clave-123');

      await tester.tap(botonCrear);
      await tester.pump();

      expect(find.text(kErrorContrasenasDistintas), findsOneWidget);
      verificarSinRegistro();
    });

    testWidgets(
      'datos válidos: llama a registrar con el nombre recortado (RF-01-E01)',
      (tester) async {
        stubRegistrar(() async => Exito(usuarioPrueba()));
        await montar(tester);
        await llenar(tester, nombre: ' Ana ');

        await tester.tap(botonCrear);
        await tester.pump();

        verify(
          () => entorno.repo.registrar(
            nombre: 'Ana',
            correo: 'ana@correo.ec',
            contrasena: 'secreta123',
          ),
        ).called(1);
      },
    );

    testWidgets('correo ya registrado: muestra el mensaje (RF-01-E02)', (
      tester,
    ) async {
      stubRegistrar(() async => const Fallo(UsuarioYaExisteFailure()));
      await montar(tester);
      await llenar(tester);

      await tester.tap(botonCrear);
      await tester.pump();
      await tester.pump();

      expect(find.text(kErrorCorreoYaRegistrado), findsOneWidget);
    });

    testWidgets('sin conexión: mensaje de registro', (tester) async {
      stubRegistrar(() async => const Fallo(SinConexionFailure()));
      await montar(tester);
      await llenar(tester);

      await tester.tap(botonCrear);
      await tester.pump();
      await tester.pump();

      expect(find.text(kErrorSinConexionRegistro), findsOneWidget);
    });

    testWidgets('el nombre se limita a 80 caracteres', (tester) async {
      await montar(tester);

      await tester.enterText(campo(kEtiquetaNombre), 'a' * 120);

      final texto = tester
          .widget<EditableText>(
            find.descendant(
              of: campo(kEtiquetaNombre),
              matching: find.byType(EditableText),
            ),
          )
          .controller
          .text;
      expect(texto.length, 80);
    });

    testWidgets('las contraseñas nuevas declaran autofill newPassword', (
      tester,
    ) async {
      await montar(tester);

      final campos = [kEtiquetaContrasena, kEtiquetaConfirmarContrasena].map(
        (e) => tester.widget<TextField>(
          find.descendant(of: campo(e), matching: find.byType(TextField)),
        ),
      );

      for (final c in campos) {
        expect(c.autofillHints, contains(AutofillHints.newPassword));
      }
    });

    testWidgets('accesibilidad: áreas táctiles y contraste', (tester) async {
      final semantica = tester.ensureSemantics();
      await montar(tester);

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      expect(
        tester.getSize(botonCrear).height,
        greaterThanOrEqualTo(kAreaTactilMinima),
      );
      semantica.dispose();
    });

    testWidgets('al editar la contraseña se revalida la confirmación', (
      tester,
    ) async {
      await montar(tester);
      await tester.enterText(campo(kEtiquetaContrasena), 'secreta123');
      await tester.enterText(campo(kEtiquetaConfirmarContrasena), 'secreta123');
      await tester.pump();
      expect(find.text(kErrorContrasenasDistintas), findsNothing);

      await tester.enterText(campo(kEtiquetaContrasena), 'otra-distinta');
      await tester.pump();

      expect(find.text(kErrorContrasenasDistintas), findsOneWidget);
    });

    testWidgets(
      'editar la contraseña no marca error si la confirmación está vacía',
      (tester) async {
        await montar(tester);

        await tester.enterText(campo(kEtiquetaContrasena), 'secreta123');
        await tester.pump();

        expect(find.text(kErrorConfirmacionVacia), findsNothing);
      },
    );

    testWidgets('el autofill se guarda solo al iniciarse la sesión (I-1)', (
      tester,
    ) async {
      await montar(tester);
      tester.testTextInput.log.clear();

      entorno.emitir(null);
      await tester.pump();
      expect(_llamadas(tester, 'TextInput.finishAutofillContext'), isEmpty);

      entorno.emitir(usuarioPrueba());
      await tester.pump();
      expect(
        _llamadas(tester, 'TextInput.finishAutofillContext'),
        hasLength(1),
      );
    });
  });
}

List<MethodCall> _llamadas(WidgetTester tester, String metodo) =>
    tester.testTextInput.log.where((c) => c.method == metodo).toList();
