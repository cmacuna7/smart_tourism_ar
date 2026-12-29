import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';
import 'package:smart_tourism_ar/core/ui/molecules/aviso_error.dart';
import 'package:smart_tourism_ar/features/auth/domain/entities/usuario.dart';
import 'package:smart_tourism_ar/features/auth/presentation/pages/inicio_sesion_page.dart';

import '../../../../fakes/datos_prueba.dart';
import '../../../../fakes/entorno_auth_fake.dart';

void main() {
  late EntornoAuthFake entorno;

  setUp(() => entorno = EntornoAuthFake());
  tearDown(() => entorno.cerrar());

  Future<void> montar(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      envolverEnApp(const InicioSesionPage(), overrides: entorno.overrides),
    );
  }

  Finder campo(String etiqueta) => find.widgetWithText(TextFormField, etiqueta);

  Future<void> escribir(
    WidgetTester tester,
    String correo,
    String clave,
  ) async {
    await tester.enterText(campo(kEtiquetaCorreo), correo);
    await tester.enterText(campo(kEtiquetaContrasena), clave);
  }

  void stubIniciar(Future<Resultado<Usuario>> Function() respuesta) {
    when(
      () => entorno.repo.iniciarSesion(
        correo: any(named: 'correo'),
        contrasena: any(named: 'contrasena'),
      ),
    ).thenAnswer((_) => respuesta());
  }

  final botonEntrar = find.widgetWithText(FilledButton, kBotonIniciarSesion);

  group('InicioSesionPage', () {
    testWidgets('muestra titular, campos y botón', (tester) async {
      await montar(tester);

      expect(find.text(kTituloIniciarSesion), findsOneWidget);
      expect(campo(kEtiquetaCorreo), findsOneWidget);
      expect(campo(kEtiquetaContrasena), findsOneWidget);
      expect(botonEntrar, findsOneWidget);
    });

    testWidgets('el titular es un encabezado semántico', (tester) async {
      final semantica = tester.ensureSemantics();
      await montar(tester);

      expect(
        tester.getSemantics(find.text(kTituloIniciarSesion)),
        matchesSemantics(label: kTituloIniciarSesion, isHeader: true),
      );
      semantica.dispose();
    });

    testWidgets(
      'campos vacíos o inválidos: errores junto al campo y sin llamada (RF-01-E03)',
      (tester) async {
        await montar(tester);

        await tester.tap(botonEntrar);
        await tester.pump();

        expect(find.text('El correo es obligatorio'), findsOneWidget);
        expect(find.text('La contraseña es obligatoria'), findsOneWidget);
        await escribir(tester, 'sin-arroba', 'x');
        await tester.tap(botonEntrar);
        await tester.pump();
        expect(find.text('Correo no válido'), findsOneWidget);
        verifyNever(
          () => entorno.repo.iniciarSesion(
            correo: any(named: 'correo'),
            contrasena: any(named: 'contrasena'),
          ),
        );
      },
    );

    testWidgets('envía las credenciales válidas una vez (RF-01-E04)', (
      tester,
    ) async {
      stubIniciar(() async => Exito(usuarioPrueba()));
      await montar(tester);
      await escribir(tester, 'ana@correo.ec', 'secreta123');

      await tester.tap(botonEntrar);
      await tester.pump();

      verify(
        () => entorno.repo.iniciarSesion(
          correo: 'ana@correo.ec',
          contrasena: 'secreta123',
        ),
      ).called(1);
    });

    testWidgets('el botón de teclado "listo" también envía', (tester) async {
      stubIniciar(() async => Exito(usuarioPrueba()));
      await montar(tester);
      await escribir(tester, 'ana@correo.ec', 'secreta123');

      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      verify(
        () => entorno.repo.iniciarSesion(
          correo: any(named: 'correo'),
          contrasena: any(named: 'contrasena'),
        ),
      ).called(1);
    });

    testWidgets(
      'en curso: botón deshabilitado, campos de solo lectura y sin doble envío',
      (tester) async {
        final espera = Completer<Resultado<Usuario>>();
        stubIniciar(() => espera.future);
        await montar(tester);
        await escribir(tester, 'ana@correo.ec', 'secreta123');

        await tester.tap(botonEntrar);
        await tester.pump();

        final boton = tester.widget<FilledButton>(botonEntrar);
        expect(boton.enabled, isFalse);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(
          tester.widget<TextField>(find.byType(TextField).first).readOnly,
          isTrue,
        );
        await tester.tap(botonEntrar, warnIfMissed: false);
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();
        verify(
          () => entorno.repo.iniciarSesion(
            correo: any(named: 'correo'),
            contrasena: any(named: 'contrasena'),
          ),
        ).called(1);

        espera.complete(Exito(usuarioPrueba()));
        await tester.pump();
        expect(tester.widget<FilledButton>(botonEntrar).enabled, isTrue);
      },
    );

    testWidgets('credenciales inválidas: mensaje único (RF-01-E05)', (
      tester,
    ) async {
      stubIniciar(() async => const Fallo(CredencialesInvalidasFailure()));
      await montar(tester);
      await escribir(tester, 'ana@correo.ec', 'mala');

      await tester.tap(botonEntrar);
      await tester.pump();
      await tester.pump();

      expect(find.text(kErrorCredencialesInvalidas), findsOneWidget);
    });

    testWidgets('sin conexión: mensaje claro y sin fallo (RF-01-E06)', (
      tester,
    ) async {
      stubIniciar(() async => const Fallo(SinConexionFailure()));
      await montar(tester);
      await escribir(tester, 'ana@correo.ec', 'secreta123');

      await tester.tap(botonEntrar);
      await tester.pump();
      await tester.pump();

      expect(find.text(kErrorSinConexionLogin), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('correo y contraseña declaran autofill y teclado de correo', (
      tester,
    ) async {
      await montar(tester);

      final correo = tester.widget<TextField>(
        find.descendant(
          of: campo(kEtiquetaCorreo),
          matching: find.byType(TextField),
        ),
      );
      final clave = tester.widget<TextField>(
        find.descendant(
          of: campo(kEtiquetaContrasena),
          matching: find.byType(TextField),
        ),
      );

      expect(correo.autofillHints, contains(AutofillHints.username));
      expect(correo.keyboardType, TextInputType.emailAddress);
      expect(clave.autofillHints, contains(AutofillHints.password));
      expect(clave.obscureText, isTrue);
    });

    testWidgets('mostrar/ocultar contraseña funciona', (tester) async {
      await montar(tester);

      await tester.tap(find.byTooltip(kMostrarContrasena));
      await tester.pump();

      final clave = tester.widget<TextField>(
        find.descendant(
          of: campo(kEtiquetaContrasena),
          matching: find.byType(TextField),
        ),
      );
      expect(clave.obscureText, isFalse);
    });

    testWidgets('accesibilidad: áreas táctiles, etiquetas y contraste', (
      tester,
    ) async {
      final semantica = tester.ensureSemantics();
      await montar(tester);

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      expect(
        tester.getSize(botonEntrar).height,
        greaterThanOrEqualTo(kAreaTactilMinima),
      );
      semantica.dispose();
    });

    testWidgets('no desborda con fuente al 130 % ni con el teclado', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        envolverEnApp(
          const MediaQuery(
            data: MediaQueryData(
              size: Size(360, 640),
              textScaler: TextScaler.linear(1.3),
              viewInsets: EdgeInsets.only(bottom: 300),
            ),
            child: InicioSesionPage(),
          ),
          overrides: entorno.overrides,
        ),
      );

      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'no escribe el correo ni la contraseña en el árbol de errores',
      (tester) async {
        stubIniciar(() async => throw Exception('ana@correo.ec secreta123'));
        await montar(tester);
        await escribir(tester, 'ana@correo.ec', 'secreta123');

        await tester.tap(botonEntrar);
        await tester.pump();
        await tester.pump();

        expect(find.text(kErrorGenericoAuth), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(AvisoError),
            matching: find.textContaining('secreta123'),
          ),
          findsNothing,
        );
      },
    );

    testWidgets('el autofill solo se guarda al iniciarse la sesión (I-1)', (
      tester,
    ) async {
      await montar(tester);
      tester.testTextInput.log.clear();

      entorno.emitir(null);
      await tester.pump();
      expect(
        tester.testTextInput.log.where(
          (c) => c.method == 'TextInput.finishAutofillContext',
        ),
        isEmpty,
      );

      entorno.emitir(usuarioPrueba());
      await tester.pump();
      expect(
        tester.testTextInput.log.where(
          (c) => c.method == 'TextInput.finishAutofillContext',
        ),
        hasLength(1),
      );
    });
  });
}
