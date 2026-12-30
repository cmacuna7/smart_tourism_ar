import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/app/pages/panel_inicio.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/theme/tema_app.dart';

void main() {
  testWidgets('muestra el saludo y el subtítulo recibidos y ofrece reconocer', (
    tester,
  ) async {
    var reconocer = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: TemaApp.claro,
        home: Scaffold(
          body: PanelInicio(
            saludo: saludoUsuario('Ana'),
            nombre: 'Ana',
            alReconocer: () => reconocer++,
          ),
        ),
      ),
    );

    expect(find.text('Hola, Ana'), findsOneWidget);
    expect(find.text('A'), findsOneWidget);
    expect(find.text(kSubtituloInicio), findsOneWidget);

    await tester.tap(find.text(kBotonReconocerAtractivo));
    expect(reconocer, 1);
  });
}
