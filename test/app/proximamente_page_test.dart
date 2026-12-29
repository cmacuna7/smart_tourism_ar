import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/app/pages/proximamente_page.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/theme/tema_app.dart';

void main() {
  Future<void> montar(WidgetTester tester, {String? tituloAppBar}) {
    return tester.pumpWidget(
      MaterialApp(
        theme: TemaApp.claro,
        home: Scaffold(
          body: ProximamentePage(icono: Icons.map, tituloAppBar: tituloAppBar),
        ),
      ),
    );
  }

  testWidgets('sin título: solo el contenido, sin barra superior', (
    tester,
  ) async {
    await montar(tester);

    expect(find.text(kTituloProximamente), findsOneWidget);
    expect(find.text(kMensajeProximamente), findsOneWidget);
    expect(find.byType(AppBar), findsNothing);
  });

  testWidgets('con título: muestra la barra superior', (tester) async {
    await montar(tester, tituloAppBar: kNavReconocer);

    expect(find.byType(AppBar), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text(kNavReconocer),
      ),
      findsOneWidget,
    );
  });

  testWidgets('con fuente al 200 % no desborda', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: TemaApp.claro,
        home: const MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(2)),
          child: ProximamentePage(icono: Icons.map),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
  });
}
