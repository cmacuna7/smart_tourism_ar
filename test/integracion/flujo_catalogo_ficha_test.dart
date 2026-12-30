// Flujo de punta a punta de la Fase 3 a nivel de app, sin dispositivo:
// login -> catálogo -> ficha -> escuchar -> detener -> volver. Usa los 5
// atractivos reales de la semilla y los providers de contrato sobrescritos
// (repositorio en memoria y narrador simulado); no toca Firebase ni SQLite.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/app/app.dart';
import 'package:smart_tourism_ar/app/pages/inicio_page.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/atractivos/data/semilla/atractivos_semilla.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/organisms/tarjeta_atractivo.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/pages/ficha_page.dart';
import 'package:smart_tourism_ar/features/auth/presentation/pages/inicio_sesion_page.dart';

import '../fakes/atractivo_repository_fake.dart';
import '../fakes/datos_prueba.dart';
import '../fakes/entorno_auth_fake.dart';

void main() {
  late EntornoAuthFake entorno;
  late AtractivoRepositoryFake repo;

  setUp(() {
    repo = AtractivoRepositoryFake(atractivos: [...atractivosSemilla]);
    entorno = EntornoAuthFake(atractivos: repo);
  });

  tearDown(() => entorno.cerrar());

  Future<void> iniciar(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: entorno.overrides,
        child: const SmartTourismApp(),
      ),
    );
    await tester.pump();
  }

  Finder boton(String texto) => find.ancestor(
    of: find.text(texto),
    matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
  );

  Future<void> irAEscuchar(WidgetTester tester) async {
    await tester.scrollUntilVisible(
      boton(kBotonEscuchar),
      300,
      scrollable: find.byType(Scrollable).first,
    );
  }

  testWidgets('login -> catálogo -> ficha -> escuchar -> detener -> volver', (
    tester,
  ) async {
    await iniciar(tester);
    entorno.emitir(null);
    await tester.pumpAndSettle();
    expect(find.byType(InicioSesionPage), findsOneWidget);

    entorno.emitir(usuarioPrueba());
    await tester.pumpAndSettle();
    expect(find.byType(InicioPage), findsOneWidget);
    expect(find.byType(TarjetaAtractivo), findsAtLeastNWidgets(1));

    await tester.tap(find.text('Basílica del Voto Nacional'));
    await tester.pumpAndSettle();
    expect(find.byType(FichaPage), findsOneWidget);

    await irAEscuchar(tester);
    await tester.tap(boton(kBotonEscuchar));
    await tester.pumpAndSettle();
    expect(entorno.narrador.textosHablados, hasLength(1));
    expect(boton(kBotonDetener), findsOneWidget);

    await tester.tap(boton(kBotonDetener));
    await tester.pumpAndSettle();
    expect(boton(kBotonEscuchar), findsOneWidget);

    await tester.tap(find.bySemanticsLabel(kEtiquetaAtras));
    await tester.pumpAndSettle();
    expect(find.byType(InicioPage), findsOneWidget);
    expect(find.byType(FichaPage), findsNothing);
  });

  testWidgets('RF-05-E05: volver con la narración en curso la detiene', (
    tester,
  ) async {
    await iniciar(tester);
    entorno.emitir(usuarioPrueba());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Basílica del Voto Nacional'));
    await tester.pumpAndSettle();
    await irAEscuchar(tester);
    await tester.tap(boton(kBotonEscuchar));
    await tester.pumpAndSettle();
    final antes = entorno.narrador.detenciones;

    await tester.tap(find.bySemanticsLabel(kEtiquetaAtras));
    await tester.pumpAndSettle();

    expect(entorno.narrador.detenciones, greaterThan(antes));
  });

  testWidgets(
    'RF-02-E04/RNF-07: sin conexión el catálogo y la ficha se abren',
    (tester) async {
      repo.alRefrescar = () async => const Fallo(SinConexionFailure());
      await iniciar(tester);
      entorno.emitir(usuarioPrueba());
      await tester.pumpAndSettle();

      expect(find.text(kAvisoCatalogoSinConexion), findsOneWidget);
      await tester.tap(find.text('Basílica del Voto Nacional'));
      await tester.pumpAndSettle();

      expect(find.byType(FichaPage), findsOneWidget);
      expect(find.text('Basílica del Voto Nacional'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'RF-02-E06: un atractivo dado de baja no aparece en el catálogo',
    (tester) async {
      repo.efectoRefresco = () => repo.local = [
        for (final a in repo.local)
          a.id == 'basilica_voto_nacional' ? _baja(a) : a,
      ];
      await iniciar(tester);
      entorno.emitir(usuarioPrueba());
      await tester.pumpAndSettle();

      expect(find.text('Basílica del Voto Nacional'), findsNothing);
    },
  );
}

AtractivoTuristico _baja(AtractivoTuristico a) =>
    atractivoPrueba(id: a.id, nombre: a.nombre, activo: false, version: 2);
