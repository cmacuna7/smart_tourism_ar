// ignore_for_file: avoid_print
@Tags(['rendimiento'])
library;

// RNF-07: la ficha se muestra desde la caché local en 500 ms o menos. Es una
// medida de tiempo de pared (puede variar en CI lento), por eso vive aquí, con
// la etiqueta `rendimiento`, y no en la prueba de widget de la ficha.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/theme/tema_app.dart';
import 'package:smart_tourism_ar/features/atractivos/data/semilla/atractivos_semilla.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/pages/ficha_page.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/viewmodels/atractivos_dependencias.dart';

import '../fakes/atractivo_repository_fake.dart';
import '../fakes/narrador_voz_fake.dart';

void main() {
  testWidgets('RNF-07: la ficha se muestra desde caché en menos de 500 ms', (
    tester,
  ) async {
    final basilica = atractivosSemilla.first;
    final repo = AtractivoRepositoryFake(atractivos: [...atractivosSemilla]);
    final narrador = NarradorVozFake();
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Widget pagina() => ProviderScope(
      overrides: [
        atractivoRepositoryProvider.overrideWithValue(repo),
        narradorVozProvider.overrideWith((ref) => narrador),
      ],
      child: MaterialApp(
        theme: TemaApp.claro,
        home: FichaPage(
          id: basilica.id,
          alVolver: () {},
          alIrAlCatalogo: () {},
        ),
      ),
    );
    // Calentamiento: la primera composición carga fuentes e inicializa el
    // motor de pruebas; lo que importa es abrir la ficha ya con la app en marcha.
    await tester.pumpWidget(pagina());
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    final reloj = Stopwatch()..start();

    await tester.pumpWidget(pagina());
    await tester.pumpAndSettle();
    reloj.stop();

    print('RENDIMIENTO ficha desde caché: ${reloj.elapsedMilliseconds} ms');
    expect(find.text(basilica.nombre), findsOneWidget);
    expect(reloj.elapsedMilliseconds, lessThan(500));
  });
}
