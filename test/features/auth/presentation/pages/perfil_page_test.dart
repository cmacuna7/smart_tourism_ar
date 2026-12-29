import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/tipo_entidad_sync.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/auth/domain/usecases/cerrar_sesion.dart';
import 'package:smart_tourism_ar/features/auth/presentation/pages/perfil_page.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/auth_dependencias.dart';

import '../../../../fakes/datos_prueba.dart';
import '../../../../fakes/entorno_auth_fake.dart';
import '../../../../fakes/mocks.dart';
import '../../../../fakes/monitor_conectividad_fake.dart';

void main() {
  late EntornoAuthFake entorno;
  late SincronizacionRepositoryMock sincronizacion;

  setUpAll(registrarFallbacks);

  setUp(() {
    entorno = EntornoAuthFake(usuarioActual: usuarioPrueba());
    sincronizacion = SincronizacionRepositoryMock();
  });
  tearDown(() => entorno.cerrar());

  void pendientes(int cantidad) {
    when(
      () => sincronizacion.idsPendientes(
        usuarioId: any(named: 'usuarioId'),
        entidad: any(named: 'entidad'),
      ),
    ).thenAnswer((inv) async {
      final primera =
          inv.namedArguments[#entidad] == TipoEntidadSync.values.first;
      return Exito(primera ? {for (var i = 0; i < cantidad; i++) 'i$i'} : {});
    });
  }

  Future<void> montar(WidgetTester tester) async {
    entorno.emitir(usuarioPrueba());
    final cerrar = CerrarSesion(
      entorno.repo,
      sincronizacion,
      MonitorConectividadFake(conectado: false),
    );
    await tester.pumpWidget(
      envolverEnApp(
        const Scaffold(body: PerfilPage()),
        overrides: [
          ...entorno.overrides,
          cerrarSesionProvider.overrideWithValue(cerrar),
        ],
      ),
    );
    await tester.pump();
  }

  final botonCerrar = find.widgetWithText(OutlinedButton, kBotonCerrarSesion);

  group('PerfilPage', () {
    testWidgets('muestra el nombre, el correo y la inicial', (tester) async {
      pendientes(0);
      await montar(tester);

      expect(find.text('Ana'), findsNWidgets(1));
      expect(find.text('ana@correo.ec'), findsOneWidget);
      expect(find.text('A'), findsOneWidget);
    });

    testWidgets('sin pendientes cierra la sesión directamente (RF-01-E09)', (
      tester,
    ) async {
      pendientes(0);
      await montar(tester);

      await tester.tap(botonCerrar);
      await tester.pump();

      verify(() => entorno.repo.cerrarSesion()).called(1);
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('con pendientes pide confirmación; cancelar no cierra', (
      tester,
    ) async {
      pendientes(2);
      await montar(tester);

      await tester.tap(botonCerrar);
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text(mensajePendientesDialogo(2)), findsOneWidget);

      await tester.tap(find.text(kBotonCancelar));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      verifyNever(() => entorno.repo.cerrarSesion());
    });

    testWidgets('con pendientes, descartar cierra la sesión', (tester) async {
      pendientes(1);
      await montar(tester);

      await tester.tap(botonCerrar);
      await tester.pumpAndSettle();
      await tester.tap(find.text(kBotonDescartarYCerrar));
      await tester.pumpAndSettle();

      verify(() => entorno.repo.cerrarSesion()).called(1);
    });

    testWidgets('tras cancelar se puede volver a pedir el cierre', (
      tester,
    ) async {
      pendientes(1);
      await montar(tester);

      await tester.tap(botonCerrar);
      await tester.pumpAndSettle();
      await tester.tap(find.text(kBotonCancelar));
      await tester.pumpAndSettle();
      await tester.tap(botonCerrar);
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);
    });

    testWidgets('tocar fuera del diálogo equivale a cancelar', (tester) async {
      pendientes(2);
      await montar(tester);
      await tester.tap(botonCerrar);
      await tester.pumpAndSettle();

      await tester.tapAt(const Offset(2, 2));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      verifyNever(() => entorno.repo.cerrarSesion());
      await tester.tap(botonCerrar);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
    });

    testWidgets('el botón atrás del sistema equivale a cancelar', (
      tester,
    ) async {
      pendientes(2);
      await montar(tester);
      await tester.tap(botonCerrar);
      await tester.pumpAndSettle();

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      verifyNever(() => entorno.repo.cerrarSesion());
    });

    testWidgets('si no se pudo comprobar lo pendiente pide confirmar (B-2)', (
      tester,
    ) async {
      when(
        () => sincronizacion.idsPendientes(
          usuarioId: any(named: 'usuarioId'),
          entidad: any(named: 'entidad'),
        ),
      ).thenAnswer((_) async => const Fallo(AlmacenamientoFailure()));
      await montar(tester);

      await tester.tap(botonCerrar);
      await tester.pumpAndSettle();

      expect(find.text(kTituloNoSeComprobo), findsOneWidget);
      expect(find.text(kMensajeNoSeComprobo), findsOneWidget);
      verifyNever(() => entorno.repo.cerrarSesion());
    });

    testWidgets('"cerrar de todos modos" cierra sin recontar', (tester) async {
      when(
        () => sincronizacion.idsPendientes(
          usuarioId: any(named: 'usuarioId'),
          entidad: any(named: 'entidad'),
        ),
      ).thenAnswer((_) async => const Fallo(AlmacenamientoFailure()));
      await montar(tester);
      await tester.tap(botonCerrar);
      await tester.pumpAndSettle();

      await tester.tap(find.text(kBotonCerrarDeTodosModos));
      await tester.pumpAndSettle();

      verify(() => entorno.repo.cerrarSesion()).called(1);
    });

    testWidgets('cancelar el diálogo de "no se pudo comprobar" no cierra', (
      tester,
    ) async {
      when(
        () => sincronizacion.idsPendientes(
          usuarioId: any(named: 'usuarioId'),
          entidad: any(named: 'entidad'),
        ),
      ).thenAnswer((_) async => const Fallo(AlmacenamientoFailure()));
      await montar(tester);
      await tester.tap(botonCerrar);
      await tester.pumpAndSettle();

      await tester.tap(find.text(kBotonCancelar));
      await tester.pumpAndSettle();

      verifyNever(() => entorno.repo.cerrarSesion());
      expect(find.byType(AlertDialog), findsNothing);
    });
  });
}
