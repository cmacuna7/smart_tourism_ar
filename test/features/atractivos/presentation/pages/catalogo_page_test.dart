import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/core/theme/tema_app.dart';
import 'package:smart_tourism_ar/features/atractivos/data/semilla/atractivos_semilla.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/value_objects/resumen_refresco.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/organisms/tarjeta_atractivo.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/pages/catalogo_page.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/viewmodels/atractivos_dependencias.dart';

import '../../../../fakes/atractivo_repository_fake.dart';
import '../../../../fakes/datos_prueba.dart';

void main() {
  late AtractivoRepositoryFake repo;
  late List<String> abiertos;

  setUp(() {
    repo = AtractivoRepositoryFake(atractivos: [...atractivosSemilla]);
    abiertos = [];
  });

  Future<void> montar(
    WidgetTester tester, {
    double escala = 1,
    Widget? encabezado,
    bool esperar = true,
  }) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [atractivoRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp(
          theme: TemaApp.claro,
          home: MediaQuery(
            data: MediaQueryData(
              size: const Size(400, 900),
              textScaler: TextScaler.linear(escala),
            ),
            child: Scaffold(
              body: CatalogoPage(
                alAbrirAtractivo: abiertos.add,
                encabezado: encabezado,
              ),
            ),
          ),
        ),
      ),
    );
    if (esperar) await tester.pumpAndSettle();
  }

  group('CatalogoPage: estados', () {
    testWidgets('cargando: progreso accesible', (tester) async {
      repo.compuerta = Completer<void>();
      await montar(tester, esperar: false);
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.bySemanticsLabel(kCargandoCatalogo), findsOneWidget);

      repo.compuerta!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('éxito: una tarjeta por atractivo y el título', (tester) async {
      await montar(tester, encabezado: const Text('Hola, Ana'));

      expect(find.text('Hola, Ana'), findsOneWidget);
      expect(find.text(kTituloCatalogo), findsOneWidget);
      expect(find.byType(TarjetaAtractivo), findsAtLeastNWidgets(1));
      expect(find.text('Basílica del Voto Nacional'), findsOneWidget);
    });

    testWidgets('tocar una tarjeta abre ese atractivo por id', (tester) async {
      await montar(tester);

      await tester.tap(find.text('Basílica del Voto Nacional'));

      expect(abiertos, ['basilica_voto_nacional']);
    });

    testWidgets('RF-02-E03: sin caché y sin conexión pide conectarse', (
      tester,
    ) async {
      repo
        ..local = []
        ..alRefrescar = () async => const Fallo(SinConexionFailure());
      await montar(tester);

      expect(find.text(kMensajeCatalogoVacioSinConexion), findsOneWidget);
      expect(find.text(kAvisoCatalogoSinConexion), findsOneWidget);

      repo.alRefrescar = () async => const Exito(
        ResumenRefresco(nuevos: 0, actualizados: 0, desactivados: 0),
      );
      repo.efectoRefresco = () => repo.local = [...atractivosSemilla];
      await tester.tap(find.text(kBotonReintentar));
      await tester.pumpAndSettle();

      expect(find.byType(TarjetaAtractivo), findsAtLeastNWidgets(1));
      expect(find.text(kMensajeCatalogoVacioSinConexion), findsNothing);
    });

    testWidgets('catálogo realmente vacío: mensaje general', (tester) async {
      repo.local = [];
      await montar(tester);

      expect(find.text(kTituloCatalogoVacio), findsOneWidget);
      expect(find.text(kMensajeCatalogoVacio), findsOneWidget);
    });

    testWidgets('error de lectura local: mensaje y reintento', (tester) async {
      repo.falloLectura = const AlmacenamientoFailure();
      await montar(tester);
      expect(find.text(kTituloErrorCatalogo), findsOneWidget);

      repo.falloLectura = null;
      await tester.tap(find.text(kBotonReintentar));
      await tester.pumpAndSettle();

      expect(find.text(kTituloErrorCatalogo), findsNothing);
      expect(find.byType(TarjetaAtractivo), findsAtLeastNWidgets(1));
    });

    testWidgets(
      'RF-02-E02: sin conexión con caché muestra la lista y el aviso',
      (tester) async {
        repo.alRefrescar = () async => const Fallo(SinConexionFailure());
        await montar(tester);

        expect(find.text(kAvisoCatalogoSinConexion), findsOneWidget);
        expect(find.byType(TarjetaAtractivo), findsAtLeastNWidgets(1));
      },
    );

    testWidgets('RF-02-E07: timeout conserva la lista con el aviso', (
      tester,
    ) async {
      repo.alRefrescar = () async => const Fallo(TiempoAgotadoFailure());
      await montar(tester);

      expect(find.text(kAvisoCatalogoNoActualizado), findsOneWidget);
      expect(find.byType(TarjetaAtractivo), findsAtLeastNWidgets(1));
    });
  });

  group('CatalogoPage: búsqueda y refresco', () {
    testWidgets('RF-02-E05: filtra por nombre sin tildes y limpia', (
      tester,
    ) async {
      await montar(tester);

      await tester.enterText(find.byType(TextField), 'basilica');
      await tester.pumpAndSettle();
      expect(find.byType(TarjetaAtractivo), findsOneWidget);
      expect(find.text('Basílica del Voto Nacional'), findsOneWidget);

      await tester.tap(find.byTooltip(kLimpiarBusqueda));
      await tester.pumpAndSettle();
      expect(find.byType(TarjetaAtractivo).evaluate().length, greaterThan(1));
    });

    testWidgets('RF-02-E05: sin coincidencias muestra "Sin resultados"', (
      tester,
    ) async {
      await montar(tester);

      await tester.enterText(find.byType(TextField), 'zzzz');
      await tester.pumpAndSettle();

      expect(find.text(kTituloSinResultados), findsOneWidget);
      expect(find.byType(TarjetaAtractivo), findsNothing);
    });

    testWidgets('pull-to-refresh vuelve a refrescar el catálogo', (
      tester,
    ) async {
      await montar(tester);
      expect(repo.refrescos, 1);

      await tester.fling(
        find.byType(CustomScrollView),
        const Offset(0, 400),
        1000,
      );
      await tester.pumpAndSettle();

      expect(repo.refrescos, 2);
    });
  });

  group('CatalogoPage: accesibilidad', () {
    testWidgets('áreas táctiles, etiquetas y contraste', (tester) async {
      final semantica = tester.ensureSemantics();
      await montar(tester);

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      semantica.dispose();
    });

    testWidgets('contraste y áreas también en los estados vacío y de aviso', (
      tester,
    ) async {
      final semantica = tester.ensureSemantics();
      repo
        ..local = []
        ..alRefrescar = () async => const Fallo(SinConexionFailure());
      await montar(tester);

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      semantica.dispose();
    });

    testWidgets('la tarjeta es un botón con nombre, categoría y pista', (
      tester,
    ) async {
      final semantica = tester.ensureSemantics();
      await montar(tester);

      final nodo = tester.getSemantics(find.byType(TarjetaAtractivo).first);

      expect(nodo.label, contains('Basílica del Voto Nacional'));
      expect(nodo.label, contains(kCategoriaSitioHistorico));
      expect(nodo.hint, kHintAbrirFicha);
      semantica.dispose();
    });

    testWidgets('texto al 130 % sin desbordes', (tester) async {
      await montar(tester, escala: 1.3, encabezado: const Text('Hola, Ana'));

      expect(tester.takeException(), isNull);
      expect(find.byType(TarjetaAtractivo), findsAtLeastNWidgets(1));
    });

    testWidgets('texto al 130 % en el estado vacío sin desbordes', (
      tester,
    ) async {
      repo.local = [];
      await montar(tester, escala: 1.3);

      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('usa los datos de prueba genéricos sin imágenes reales', (
    tester,
  ) async {
    repo.local = [atractivoPrueba(nombre: 'Lugar Genérico')];
    await montar(tester);

    expect(find.text('Lugar Genérico'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
