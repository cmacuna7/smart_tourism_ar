import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/tipo_entidad_sync.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/auth/domain/entities/usuario.dart';
import 'package:smart_tourism_ar/features/auth/domain/usecases/cerrar_sesion.dart';
import 'package:smart_tourism_ar/features/auth/domain/usecases/iniciar_sesion.dart';
import 'package:smart_tourism_ar/features/auth/domain/usecases/observar_sesion.dart';
import 'package:smart_tourism_ar/features/auth/domain/usecases/registrar_turista.dart';
import 'package:smart_tourism_ar/features/auth/domain/value_objects/resultado_cierre_sesion.dart';
import 'package:smart_tourism_ar/features/sincronizacion/domain/value_objects/resumen_sincronizacion.dart';

import '../../../fakes/datos_prueba.dart';
import '../../../fakes/mocks.dart';
import '../../../fakes/monitor_conectividad_fake.dart';

void main() {
  late AuthRepositoryMock auth;

  setUpAll(registrarFallbacks);
  setUp(() => auth = AuthRepositoryMock());

  group('Usuario', () {
    test('valida id, nombre y fecha UTC', () {
      expect(
        () => Usuario(
          id: '',
          nombre: 'Ana',
          correo: 'a@b.ec',
          rol: RolUsuario.turista,
          fechaCreacionUtc: DateTime.utc(2026),
        ),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => Usuario(
          id: 'u',
          nombre: '',
          correo: 'a@b.ec',
          rol: RolUsuario.turista,
          fechaCreacionUtc: DateTime.utc(2026),
        ),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => Usuario(
          id: 'u',
          nombre: 'Ana',
          correo: 'a@b.ec',
          rol: RolUsuario.turista,
          fechaCreacionUtc: DateTime(2026),
        ),
        throwsA(isA<AssertionError>()),
      );
    });
  });

  group('RegistrarTurista', () {
    test('con datos inválidos devuelve ValidacionFailure por campo', () async {
      final resultado = await RegistrarTurista(auth)(
        nombre: '',
        correo: 'malo',
        contrasena: '123',
      );
      final failure = (resultado as Fallo).failure as ValidacionFailure;
      expect(
        failure.errores.keys,
        containsAll(['nombre', 'correo', 'contrasena']),
      );
      verifyNever(
        () => auth.registrar(
          nombre: any(named: 'nombre'),
          correo: any(named: 'correo'),
          contrasena: any(named: 'contrasena'),
        ),
      );
    });

    test('con datos válidos recorta nombre y correo y delega', () async {
      when(
        () => auth.registrar(
          nombre: 'Ana',
          correo: 'ana@correo.ec',
          contrasena: 'clave-segura',
        ),
      ).thenAnswer((_) async => Exito(usuarioPrueba()));

      final resultado = await RegistrarTurista(auth)(
        nombre: ' Ana ',
        correo: ' ana@correo.ec ',
        contrasena: 'clave-segura',
      );

      expect(resultado, isA<Exito<Usuario>>());
    });
  });

  group('IniciarSesion', () {
    test('valida correo y contraseña antes de llamar', () async {
      final resultado = await IniciarSesion(auth)(correo: '', contrasena: '');
      expect((resultado as Fallo).failure, isA<ValidacionFailure>());
    });

    test('con datos válidos delega en el repositorio', () async {
      when(() => auth.iniciarSesion(correo: 'ana@correo.ec', contrasena: 'x'))
          .thenAnswer((_) async => const Fallo(CredencialesInvalidasFailure()));

      final resultado = await IniciarSesion(auth)(
        correo: 'ana@correo.ec',
        contrasena: 'x',
      );

      expect((resultado as Fallo).failure, isA<CredencialesInvalidasFailure>());
    });
  });

  test('ObservarSesion expone el stream del repositorio', () async {
    final usuario = usuarioPrueba();
    when(() => auth.observarSesion()).thenAnswer((_) => Stream.value(usuario));
    expect(await ObservarSesion(auth)().first, usuario);
  });

  group('CerrarSesion', () {
    late SincronizacionRepositoryMock sync;
    late MonitorConectividadFake red;

    CerrarSesion crear([Duration tope = const Duration(milliseconds: 50)]) =>
        CerrarSesion(auth, sync, red, tope);

    void pendientes(Map<TipoEntidadSync, Set<String>> ids) {
      for (final tipo in TipoEntidadSync.values) {
        when(() => sync.idsPendientes(usuarioId: 'u1', entidad: tipo))
            .thenAnswer((_) async => Exito(ids[tipo] ?? <String>{}));
      }
    }

    setUp(() {
      sync = SincronizacionRepositoryMock();
      when(() => sync.esperarFin()).thenAnswer((_) async {});
      red = MonitorConectividadFake();
      when(() => auth.usuarioActual).thenReturn(usuarioPrueba());
      when(() => auth.cerrarSesion())
          .thenAnswer((_) async => const Exito(null));
    });

    test('sin pendientes cierra la sesión', () async {
      pendientes({});
      final resultado = await crear()();
      expect((resultado as Exito).valor, isA<SesionCerrada>());
      verify(() => auth.cerrarSesion()).called(1);
      verifyNever(() => sync.sincronizarPendientes(any()));
    });

    test('sin sesión cierra directamente', () async {
      when(() => auth.usuarioActual).thenReturn(null);
      final resultado = await crear()();
      expect((resultado as Exito).valor, isA<SesionCerrada>());
    });

    test(
      'con pendientes y red sincroniza; si quedan, avisa sin cerrar',
      () async {
        pendientes({
          TipoEntidadSync.visita: {'v1'},
          TipoEntidadSync.favorito: {'a1', 'a2'},
        });
        when(() => sync.sincronizarPendientes('u1')).thenAnswer(
          (_) async => const Exito(
            ResumenSincronizacion(enviadas: 0, pendientes: 3, fallidas: 0),
          ),
        );

        final resultado = await crear()();

        final valor = (resultado as Exito).valor as HayPendientes;
        expect(valor.cantidad, 3);
        verify(() => sync.sincronizarPendientes('u1')).called(1);
        verifyNever(() => auth.cerrarSesion());
      },
    );

    test('con pendientes y sin red no intenta sincronizar', () async {
      red.cambiar(conectado: false);
      pendientes({
        TipoEntidadSync.reconocimiento: {'r1'},
      });
      final resultado = await crear()();
      expect(((resultado as Exito).valor as HayPendientes).cantidad, 1);
      verifyNever(() => sync.sincronizarPendientes(any()));
    });

    test(
      'si la sincronización agota el tope, avisa de los pendientes',
      () async {
        pendientes({
          TipoEntidadSync.visita: {'v1'},
        });
        when(() => sync.sincronizarPendientes('u1')).thenAnswer(
          (_) => Completer<Resultado<ResumenSincronizacion>>().future,
        );

        final resultado = await crear(const Duration(milliseconds: 10))();

        expect(((resultado as Exito).valor as HayPendientes).cantidad, 1);
      },
    );

    test(
      'espera el fin de la ejecución en curso antes de sincronizar',
      () async {
        pendientes({
          TipoEntidadSync.visita: {'v1'},
        });
        when(() => sync.sincronizarPendientes('u1')).thenAnswer(
          (_) async => const Exito(
            ResumenSincronizacion(enviadas: 1, pendientes: 1, fallidas: 0),
          ),
        );

        await crear()();

        verifyInOrder([
          () => sync.esperarFin(),
          () => sync.sincronizarPendientes('u1'),
        ]);
      },
    );

    test('el tope también cubre la espera del fin de la ejecución', () async {
      pendientes({
        TipoEntidadSync.visita: {'v1'},
      });
      when(() => sync.esperarFin()).thenAnswer((_) => Completer<void>().future);

      final resultado = await crear(const Duration(milliseconds: 10))();

      expect(((resultado as Exito).valor as HayPendientes).cantidad, 1);
      verifyNever(() => sync.sincronizarPendientes(any()));
    });

    test('descartarPendientes cierra sin consultar la cola', () async {
      final resultado = await crear()(descartarPendientes: true);
      expect((resultado as Exito).valor, isA<SesionCerrada>());
      verifyNever(
        () => sync.idsPendientes(
          usuarioId: any(named: 'usuarioId'),
          entidad: any(named: 'entidad'),
        ),
      );
    });

    test('propaga el fallo al consultar la cola o al cerrar', () async {
      when(
        () => sync.idsPendientes(
          usuarioId: any(named: 'usuarioId'),
          entidad: any(named: 'entidad'),
        ),
      ).thenAnswer((_) async => const Fallo(AlmacenamientoFailure()));
      final enCola = await crear()();
      expect((enCola as Fallo).failure, isA<AlmacenamientoFailure>());

      pendientes({});
      when(() => auth.cerrarSesion())
          .thenAnswer((_) async => const Fallo(DesconocidoFailure()));
      final alCerrar = await crear()();
      expect((alCerrar as Fallo).failure, isA<DesconocidoFailure>());
    });
  });
}
