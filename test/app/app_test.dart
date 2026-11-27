import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:smart_tourism_ar/app/app.dart';
import 'package:smart_tourism_ar/app/pages/inicio_page.dart';
import 'package:smart_tourism_ar/app/router/app_router.dart';
import 'package:smart_tourism_ar/app/router/rutas.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';

void main() {
  group('InicioPage', () {
    testWidgets('muestra el nombre y el lema de la app', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: InicioPage()));

      expect(find.text(kNombreApp), findsOneWidget);
      expect(find.text(kLemaApp), findsOneWidget);
    });

    testWidgets('expone el título como encabezado semántico', (tester) async {
      final semantica = tester.ensureSemantics();
      await tester.pumpWidget(const MaterialApp(home: InicioPage()));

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
            child: InicioPage(),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
    });
  });

  group('SmartTourismApp y router', () {
    testWidgets('arranca en la ruta inicial con tema Material 3', (
      tester,
    ) async {
      await tester.pumpWidget(const ProviderScope(child: SmartTourismApp()));

      expect(find.byType(InicioPage), findsOneWidget);
      final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.theme?.useMaterial3, isTrue);
      expect(app.darkTheme?.brightness, Brightness.dark);
    });

    test('la ruta inicial tiene nombre y path constantes', () {
      final router = crearRouter();
      addTearDown(router.dispose);

      final rutas = router.configuration.routes.whereType<GoRoute>();

      expect(rutas, hasLength(1));
      expect(rutas.single.path, Rutas.inicioPath);
      expect(rutas.single.name, Rutas.inicioNombre);
    });

    testWidgets('navegar por nombre resuelve la página de inicio', (
      tester,
    ) async {
      final router = crearRouter();
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));

      router.goNamed(Rutas.inicioNombre);
      await tester.pumpAndSettle();

      expect(find.byType(InicioPage), findsOneWidget);
    });
  });
}
