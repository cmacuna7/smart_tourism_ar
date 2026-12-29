import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_tourism_ar/app/app.dart';
import 'package:smart_tourism_ar/app/pages/cargando_sesion_page.dart';
import 'package:smart_tourism_ar/app/pages/inicio_page.dart';
import 'package:smart_tourism_ar/app/pages/navegacion_principal_page.dart';
import 'package:smart_tourism_ar/app/pages/proximamente_page.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/auth/presentation/pages/inicio_sesion_page.dart';
import 'package:smart_tourism_ar/features/auth/presentation/pages/perfil_page.dart';

import '../fakes/datos_prueba.dart';
import '../fakes/entorno_auth_fake.dart';

void main() {
  EntornoAuthFake? entorno;

  tearDown(() => entorno?.cerrar());

  Future<void> iniciar(
    WidgetTester tester, {
    bool conSesionPrevia = false,
  }) async {
    final fake = entorno = EntornoAuthFake(
      usuarioActual: conSesionPrevia ? usuarioPrueba() : null,
    );
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(overrides: fake.overrides, child: const SmartTourismApp()),
    );
    await tester.pump();
  }

  Future<void> emitir(WidgetTester tester, {required bool conSesion}) async {
    entorno!.emitir(conSesion ? usuarioPrueba() : null);
    await tester.pumpAndSettle();
  }

  group('CargandoSesionPage', () {
    testWidgets('muestra el nombre, el lema y un progreso accesible', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: CargandoSesionPage()));

      expect(find.text(kNombreApp), findsOneWidget);
      expect(find.text(kLemaApp), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('expone el título como encabezado semántico', (tester) async {
      final semantica = tester.ensureSemantics();
      await tester.pumpWidget(const MaterialApp(home: CargandoSesionPage()));

      expect(
        tester.getSemantics(find.text(kNombreApp)),
        matchesSemantics(label: kNombreApp, isHeader: true),
      );
      semantica.dispose();
    });

    testWidgets('no desborda con fuente grande', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(2)),
            child: CargandoSesionPage(),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
    });
  });

  group('SmartTourismApp', () {
    testWidgets('usa Material 3 y tema oscuro', (tester) async {
      await iniciar(tester);

      final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.theme?.useMaterial3, isTrue);
      expect(app.darkTheme?.brightness, Brightness.dark);
    });

    testWidgets('arranque sin resolver: espera, no parpadea el login', (
      tester,
    ) async {
      await iniciar(tester);

      expect(find.byType(CargandoSesionPage), findsOneWidget);
      expect(find.byType(InicioSesionPage), findsNothing);
    });

    testWidgets('sin sesión llega al login (RF-01-E08)', (tester) async {
      await iniciar(tester);

      await emitir(tester, conSesion: false);

      expect(find.byType(InicioSesionPage), findsOneWidget);
    });

    testWidgets('con sesión previa entra directo al inicio (RF-01-E07)', (
      tester,
    ) async {
      await iniciar(tester, conSesionPrevia: true);
      await tester.pumpAndSettle();

      expect(find.byType(InicioPage), findsOneWidget);
      expect(find.text('Hola, Ana'), findsOneWidget);
    });

    testWidgets('iniciar sesión lleva del login al inicio', (tester) async {
      await iniciar(tester);
      await emitir(tester, conSesion: false);

      await emitir(tester, conSesion: true);

      expect(find.byType(InicioPage), findsOneWidget);
      expect(find.byType(InicioSesionPage), findsNothing);
    });

    testWidgets('el enlace del login abre el registro y viceversa', (
      tester,
    ) async {
      await iniciar(tester);
      await emitir(tester, conSesion: false);

      await tester.tap(find.text(kEnlaceIrARegistro));
      await tester.pumpAndSettle();
      expect(find.text(kTituloRegistro), findsOneWidget);

      await tester.tap(find.text(kEnlaceIrAIniciarSesion));
      await tester.pumpAndSettle();
      expect(find.text(kTituloIniciarSesion), findsOneWidget);
    });
  });

  group('B-4: sesión no reflejada tras un login exitoso', () {
    testWidgets('con el stream de sesión fallido, el login llega al inicio', (
      tester,
    ) async {
      await iniciar(tester);
      entorno!.fallarSesion();
      await tester.pumpAndSettle();
      expect(find.byType(InicioSesionPage), findsOneWidget);
      when(
        () => entorno!.repo.iniciarSesion(
          correo: any(named: 'correo'),
          contrasena: any(named: 'contrasena'),
        ),
      ).thenAnswer((_) async {
        when(() => entorno!.repo.usuarioActual).thenReturn(usuarioPrueba());
        return Exito(usuarioPrueba());
      });

      await tester.enterText(
        find.widgetWithText(TextFormField, kEtiquetaCorreo),
        'ana@correo.ec',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, kEtiquetaContrasena),
        'secreta123',
      );
      await tester.tap(find.widgetWithText(FilledButton, kBotonIniciarSesion));
      await tester.pumpAndSettle();

      expect(find.byType(InicioPage), findsOneWidget);
    });
  });

  group('navegación principal (barra inferior)', () {
    Future<void> conSesion(WidgetTester tester) async {
      await iniciar(tester, conSesionPrevia: true);
      await tester.pumpAndSettle();
    }

    testWidgets('muestra las 5 pestañas', (tester) async {
      await conSesion(tester);

      for (final etiqueta in [
        kNavInicio,
        kNavMapa,
        kNavReconocer,
        kNavVisitas,
        kNavPerfil,
      ]) {
        expect(
          find.bySemanticsLabel(etiqueta),
          findsOneWidget,
          reason: etiqueta,
        );
      }
    });

    testWidgets('Mapa y Visitas muestran "Próximamente"', (tester) async {
      await conSesion(tester);

      await tester.tap(find.bySemanticsLabel(kNavMapa));
      await tester.pumpAndSettle();
      expect(find.byType(ProximamentePage), findsOneWidget);
      expect(find.text(kTituloProximamente), findsOneWidget);

      await tester.tap(find.bySemanticsLabel(kNavVisitas));
      await tester.pumpAndSettle();
      expect(find.text(kTituloProximamente), findsOneWidget);
    });

    testWidgets('Reconocer abre su pantalla propia y se puede volver', (
      tester,
    ) async {
      await conSesion(tester);

      await tester.tap(find.bySemanticsLabel(kNavReconocer));
      await tester.pumpAndSettle();
      expect(find.byType(NavegacionPrincipalPage), findsNothing);
      expect(find.text(kTituloProximamente), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(InicioPage), findsOneWidget);
    });

    testWidgets('el botón del inicio también abre Reconocer', (tester) async {
      await conSesion(tester);

      await tester.tap(find.text(kBotonReconocerAtractivo));
      await tester.pumpAndSettle();

      expect(find.text(kTituloProximamente), findsOneWidget);
    });

    testWidgets('Perfil muestra los datos del usuario', (tester) async {
      await conSesion(tester);

      await tester.tap(find.bySemanticsLabel(kNavPerfil));
      await tester.pumpAndSettle();
      expect(find.byType(PerfilPage), findsOneWidget);
      expect(find.text('ana@correo.ec'), findsOneWidget);
    });

    test('ida y vuelta entre ramas del shell e índices de la barra', () {
      for (var rama = 0; rama < 4; rama++) {
        final indice = indiceBarraDeRama(rama);
        expect(indice, isNot(kIndiceReconocer), reason: 'rama $rama');
        expect(ramaDeIndiceBarra(indice), rama);
      }
      expect(kIndiceReconocer, 2);
    });

    test('mapeo entre ramas del shell e índices de la barra', () {
      expect([for (var r = 0; r < 4; r++) indiceBarraDeRama(r)], [0, 1, 3, 4]);
      expect([0, 1, 3, 4].map(ramaDeIndiceBarra), [0, 1, 2, 3]);
    });
  });
}
