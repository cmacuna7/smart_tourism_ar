import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:smart_tourism_ar/app/pages/cargando_sesion_page.dart';
import 'package:smart_tourism_ar/app/pages/inicio_page.dart';
import 'package:smart_tourism_ar/app/pages/ruta_no_encontrada_page.dart';
import 'package:smart_tourism_ar/app/router/app_router.dart';
import 'package:smart_tourism_ar/app/router/rutas.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/theme/tema_app.dart';
import 'package:smart_tourism_ar/features/auth/presentation/pages/inicio_sesion_page.dart';
import 'package:smart_tourism_ar/features/auth/presentation/pages/registro_page.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/estado_sesion.dart';

import '../../fakes/datos_prueba.dart';
import '../../fakes/entorno_auth_fake.dart';

void main() {
  late EntornoAuthFake entorno;
  late ValueNotifier<EstadoSesion> sesion;
  late GoRouter router;

  setUp(() {
    entorno = EntornoAuthFake();
    sesion = ValueNotifier<EstadoSesion>(const SesionCargando());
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
    await tester.pump();
  }

  String ruta() => router.state.uri.path;

  group('router: estados de sesión (RF-01-E08)', () {
    testWidgets('cargando: muestra la espera, sin pantalla de login', (
      tester,
    ) async {
      await montar(tester);

      expect(find.byType(CargandoSesionPage), findsOneWidget);
      expect(find.byType(InicioSesionPage), findsNothing);
      expect(ruta(), Rutas.cargandoPath);
    });

    testWidgets('sin sesión: la ruta inicial redirige a /login', (
      tester,
    ) async {
      sesion.value = const SinSesion();

      await montar(tester);

      expect(find.byType(InicioSesionPage), findsOneWidget);
      expect(ruta(), Rutas.loginPath);
    });

    testWidgets('sin sesión: abrir una ruta protegida lleva a /login', (
      tester,
    ) async {
      sesion.value = const SinSesion();
      await montar(tester);

      for (final destino in [
        Rutas.mapaPath,
        Rutas.reconocerPath,
        '/catalogo',
      ]) {
        router.go(destino);
        await tester.pumpAndSettle();
        expect(ruta(), Rutas.loginPath, reason: destino);
      }
    });

    testWidgets('sin sesión: se puede ir a /registro y volver', (tester) async {
      sesion.value = const SinSesion();
      await montar(tester);

      router.goNamed(Rutas.registroNombre);
      await tester.pumpAndSettle();
      expect(find.byType(RegistroPage), findsOneWidget);

      router.goNamed(Rutas.loginNombre);
      await tester.pumpAndSettle();
      expect(find.byType(InicioSesionPage), findsOneWidget);
    });

    testWidgets('con sesión: se llega al inicio y /login redirige a inicio', (
      tester,
    ) async {
      sesion.value = SesionIniciada(usuarioPrueba());
      await montar(tester);
      expect(find.byType(InicioPage), findsOneWidget);

      router.go(Rutas.loginPath);
      await tester.pumpAndSettle();
      expect(ruta(), Rutas.inicioPath);

      router.go(Rutas.registroPath);
      await tester.pumpAndSettle();
      expect(ruta(), Rutas.inicioPath);
    });

    testWidgets('al resolverse la sesión se reevalúa (refreshListenable)', (
      tester,
    ) async {
      await montar(tester);
      expect(find.byType(CargandoSesionPage), findsOneWidget);

      sesion.value = SesionIniciada(usuarioPrueba());
      await tester.pumpAndSettle();
      expect(find.byType(InicioPage), findsOneWidget);

      sesion.value = const SinSesion();
      await tester.pumpAndSettle();
      expect(find.byType(InicioSesionPage), findsOneWidget);
      expect(ruta(), Rutas.loginPath);
    });

    testWidgets('las rutas tienen nombre y path constantes', (tester) async {
      final nombres = <String>{};
      void recoger(List<RouteBase> rutas) {
        for (final r in rutas) {
          if (r is GoRoute && r.name != null) nombres.add(r.name!);
          recoger(r.routes);
        }
      }

      recoger(router.configuration.routes);

      expect(nombres, {
        Rutas.cargandoNombre,
        Rutas.loginNombre,
        Rutas.registroNombre,
        Rutas.reconocerNombre,
        Rutas.atractivoNombre,
        Rutas.inicioNombre,
        Rutas.mapaNombre,
        Rutas.visitasNombre,
        Rutas.perfilNombre,
      });
    });

    testWidgets(
      'ruta desconocida con sesión: página propia sin URI ni excepción (B-6)',
      (tester) async {
        sesion.value = SesionIniciada(usuarioPrueba());
        await montar(tester);

        router.go('/secreto/ruta-inexistente?token=abc');
        await tester.pumpAndSettle();

        expect(find.byType(RutaNoEncontradaPage), findsOneWidget);
        expect(find.text(kTituloRutaNoEncontrada), findsOneWidget);
        expect(find.textContaining('secreto'), findsNothing);
        expect(find.textContaining('abc'), findsNothing);
        expect(find.textContaining('Exception'), findsNothing);

        await tester.tap(find.text(kBotonIrAlInicio));
        await tester.pumpAndSettle();
        expect(find.byType(InicioPage), findsOneWidget);
      },
    );

    testWidgets('ruta desconocida sin sesión: va al login', (tester) async {
      sesion.value = const SinSesion();
      await montar(tester);

      router.go('/no-existe');
      await tester.pumpAndSettle();

      expect(ruta(), Rutas.loginPath);
      expect(find.byType(RutaNoEncontradaPage), findsNothing);
    });

    testWidgets('cerrar sesión con /reconocer apilada deja solo /login', (
      tester,
    ) async {
      sesion.value = SesionIniciada(usuarioPrueba());
      await montar(tester);
      unawaited(router.pushNamed(Rutas.reconocerNombre));
      await tester.pumpAndSettle();
      expect(ruta(), Rutas.reconocerPath);
      expect(router.canPop(), isTrue);

      sesion.value = const SinSesion();
      await tester.pumpAndSettle();

      expect(ruta(), Rutas.loginPath);
      expect(find.byType(InicioSesionPage), findsOneWidget);
      expect(router.canPop(), isFalse);
      expect(find.text(kTituloProximamente), findsNothing);
    });
  });
}
