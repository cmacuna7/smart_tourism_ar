import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:smart_tourism_ar/app/pages/inicio_page.dart';
import 'package:smart_tourism_ar/app/router/app_router.dart';
import 'package:smart_tourism_ar/app/router/redireccion_sesion.dart';
import 'package:smart_tourism_ar/app/router/rutas.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/theme/tema_app.dart';
import 'package:smart_tourism_ar/features/atractivos/data/semilla/atractivos_semilla.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/pages/ficha_page.dart';
import 'package:smart_tourism_ar/features/auth/presentation/pages/inicio_sesion_page.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/estado_sesion.dart';

import '../../fakes/atractivo_repository_fake.dart';
import '../../fakes/datos_prueba.dart';
import '../../fakes/entorno_auth_fake.dart';

void main() {
  late EntornoAuthFake entorno;
  late ValueNotifier<EstadoSesion> sesion;
  late GoRouter router;
  final id = atractivosSemilla.first.id;

  setUp(() {
    entorno = EntornoAuthFake(
      atractivos: AtractivoRepositoryFake(atractivos: [...atractivosSemilla]),
    );
    sesion = ValueNotifier<EstadoSesion>(SesionIniciada(usuarioPrueba()));
    router = crearRouter(sesion: sesion);
  });

  tearDown(() async {
    router.dispose();
    sesion.dispose();
    await entorno.cerrar();
  });

  Future<void> montar(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: entorno.overrides,
        child: MaterialApp.router(theme: TemaApp.claro, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('ruta de la ficha', () {
    test('es una ruta protegida por defecto', () {
      expect(Rutas.publicas, isNot(contains(Rutas.atractivoPath)));
      expect(
        redirigirSegunSesion(const SinSesion(), '/atractivo/$id'),
        Rutas.loginPath,
      );
      expect(
        redirigirSegunSesion(const SesionCargando(), '/atractivo/$id'),
        Rutas.cargandoPath,
      );
      expect(
        redirigirSegunSesion(SesionIniciada(usuarioPrueba()), '/atractivo/$id'),
        isNull,
      );
    });

    testWidgets('el id viaja por el path y abre la ficha', (tester) async {
      await montar(tester);

      unawaited(
        router.pushNamed(Rutas.atractivoNombre, pathParameters: {'id': id}),
      );
      await tester.pumpAndSettle();

      expect(router.state.uri.path, '/atractivo/$id');
      expect(find.byType(FichaPage), findsOneWidget);
      expect(find.text(atractivosSemilla.first.nombre), findsOneWidget);
    });

    testWidgets('sin sesión el enlace directo lleva al login', (tester) async {
      sesion.value = const SinSesion();
      await montar(tester);

      router.go('/atractivo/$id');
      await tester.pumpAndSettle();

      expect(find.byType(InicioSesionPage), findsOneWidget);
      expect(find.byType(FichaPage), findsNothing);
    });

    testWidgets('enlace directo con id inexistente: no encontrado', (
      tester,
    ) async {
      await montar(tester);

      router.go('/atractivo/no_existe');
      await tester.pumpAndSettle();

      expect(find.text(kTituloAtractivoNoEncontrado), findsOneWidget);
    });

    testWidgets('atrás sin pila (enlace directo) va al inicio', (tester) async {
      await montar(tester);
      router.go('/atractivo/$id');
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel(kEtiquetaAtras));
      await tester.pumpAndSettle();

      expect(find.byType(InicioPage), findsOneWidget);
    });

    testWidgets('atrás con pila vuelve al catálogo', (tester) async {
      await montar(tester);
      unawaited(
        router.pushNamed(Rutas.atractivoNombre, pathParameters: {'id': id}),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel(kEtiquetaAtras));
      await tester.pumpAndSettle();

      expect(router.state.uri.path, Rutas.inicioPath);
      expect(find.byType(FichaPage), findsNothing);
    });
  });
}
