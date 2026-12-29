import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/tipo_entidad_sync.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/auth/domain/usecases/cerrar_sesion.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/auth_dependencias.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/cierre_sesion_viewmodel.dart';

import '../../../../fakes/datos_prueba.dart';
import '../../../../fakes/entorno_auth_fake.dart';
import '../../../../fakes/mocks.dart';
import '../../../../fakes/monitor_conectividad_fake.dart';

void main() {
  late EntornoAuthFake entorno;
  late SincronizacionRepositoryMock sincronizacion;
  late ProviderContainer contenedor;

  setUpAll(registrarFallbacks);

  setUp(() {
    entorno = EntornoAuthFake(usuarioActual: usuarioPrueba());
    sincronizacion = SincronizacionRepositoryMock();
    // Sin conexión: el caso de uso no intenta sincronizar, solo cuenta.
    final cerrar = CerrarSesion(
      entorno.repo,
      sincronizacion,
      MonitorConectividadFake(conectado: false),
    );
    contenedor = ProviderContainer(
      overrides: [
        ...entorno.overrides,
        cerrarSesionProvider.overrideWithValue(cerrar),
      ],
    );
    contenedor.listen(cierreSesionViewModelProvider, (_, _) {});
  });

  tearDown(() async {
    contenedor.dispose();
    await entorno.cerrar();
  });

  void pendientes(int cantidad) {
    when(
      () => sincronizacion.idsPendientes(
        usuarioId: any(named: 'usuarioId'),
        entidad: any(named: 'entidad'),
      ),
    ).thenAnswer((inv) async {
      final entidad = inv.namedArguments[#entidad] as TipoEntidadSync;
      final esPrimera = entidad == TipoEntidadSync.values.first;
      return Exito(
        esPrimera ? {for (var i = 0; i < cantidad; i++) 'id$i'} : {},
      );
    });
  }

  EstadoCierreSesion leer() => contenedor.read(cierreSesionViewModelProvider);
  CierreSesionViewModel vm() =>
      contenedor.read(cierreSesionViewModelProvider.notifier);

  group('CierreSesionViewModel', () {
    test('sin pendientes cierra la sesión (RF-01-E09)', () async {
      pendientes(0);

      await vm().cerrar();

      verify(() => entorno.repo.cerrarSesion()).called(1);
      expect(leer(), const EstadoCierreSesion());
    });

    test('con pendientes pide confirmación y no cierra', () async {
      pendientes(3);

      await vm().cerrar();

      verifyNever(() => entorno.repo.cerrarSesion());
      expect(leer().pendientes, 3);
      expect(leer().cerrando, isFalse);
    });

    test('descartar pendientes cierra igualmente', () async {
      pendientes(3);

      await vm().cerrar(descartarPendientes: true);

      verify(() => entorno.repo.cerrarSesion()).called(1);
      expect(leer().pendientes, isNull);
    });

    test('cancelar limpia la petición de confirmación', () async {
      pendientes(2);
      await vm().cerrar();

      vm().cancelarCierre();

      expect(leer(), const EstadoCierreSesion());
      verifyNever(() => entorno.repo.cerrarSesion());
    });

    test('un fallo al cerrar muestra un mensaje sin detalles', () async {
      pendientes(0);
      when(() => entorno.repo.cerrarSesion())
          .thenAnswer((_) async => const Fallo(DesconocidoFailure()));

      await vm().cerrar();

      expect(leer().mensajeError, kErrorCerrarSesion);
      expect(leer().cerrando, isFalse);
    });

    test(
      'un fallo al contar pendientes pide confirmar el cierre (B-2)',
      () async {
        when(
          () => sincronizacion.idsPendientes(
            usuarioId: any(named: 'usuarioId'),
            entidad: any(named: 'entidad'),
          ),
        ).thenAnswer((_) async => const Fallo(AlmacenamientoFailure()));

        await vm().cerrar();

        verifyNever(() => entorno.repo.cerrarSesion());
        expect(leer().noSePudoComprobar, isTrue);
        expect(leer().mensajeError, isNull);
        expect(leer().cerrando, isFalse);
      },
    );

    test(
      'tras no poder comprobar, cerrar de todos modos omite el conteo',
      () async {
        when(
          () => sincronizacion.idsPendientes(
            usuarioId: any(named: 'usuarioId'),
            entidad: any(named: 'entidad'),
          ),
        ).thenAnswer((_) async => const Fallo(AlmacenamientoFailure()));
        await vm().cerrar();

        await vm().cerrar(descartarPendientes: true);

        verify(() => entorno.repo.cerrarSesion()).called(1);
        expect(leer(), const EstadoCierreSesion());
      },
    );

    test(
      'un Error de programación no se disfraza de fallo de dominio',
      () async {
        pendientes(0);
        when(() => entorno.repo.cerrarSesion()).thenThrow(StateError('bug'));

        await expectLater(vm().cerrar(), throwsStateError);
      },
    );

    test('una Exception inesperada da el mensaje genérico', () async {
      pendientes(0);
      when(() => entorno.repo.cerrarSesion())
          .thenThrow(Exception('detalle interno'));

      await vm().cerrar();

      expect(leer().mensajeError, kErrorCerrarSesion);
    });

    test('doble toque: solo se cierra una vez', () async {
      pendientes(0);

      final a = vm().cerrar();
      final b = vm().cerrar();
      await Future.wait([a, b]);

      verify(() => entorno.repo.cerrarSesion()).called(1);
    });
  });
}
