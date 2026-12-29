import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/sincronizacion/domain/usecases/adelantar_reintentos_de_red.dart';
import 'package:smart_tourism_ar/features/sincronizacion/domain/usecases/observar_pendientes.dart';
import 'package:smart_tourism_ar/features/sincronizacion/domain/usecases/reintentar_fallidas.dart';
import 'package:smart_tourism_ar/features/sincronizacion/domain/usecases/sincronizar_pendientes.dart';
import 'package:smart_tourism_ar/features/sincronizacion/domain/value_objects/resumen_sincronizacion.dart';

import '../../../fakes/datos_prueba.dart';
import '../../../fakes/mocks.dart';

void main() {
  late AuthRepositoryMock auth;
  late SincronizacionRepositoryMock sync;

  setUp(() {
    auth = AuthRepositoryMock();
    sync = SincronizacionRepositoryMock();
    when(() => auth.usuarioActual).thenReturn(usuarioPrueba());
  });

  group('SincronizarPendientes', () {
    test('sincroniza para el usuario actual', () async {
      const resumen = ResumenSincronizacion(
        enviadas: 2,
        pendientes: 0,
        fallidas: 0,
      );
      when(() => sync.sincronizarPendientes('u1'))
          .thenAnswer((_) async => const Exito(resumen));
      final resultado = await SincronizarPendientes(auth, sync)();
      expect((resultado as Exito<ResumenSincronizacion>).valor.enviadas, 2);
    });

    test('sin sesión no está autorizado', () async {
      when(() => auth.usuarioActual).thenReturn(null);
      final resultado = await SincronizarPendientes(auth, sync)();
      expect((resultado as Fallo).failure, isA<NoAutorizadoFailure>());
    });
  });

  group('ReintentarFallidas', () {
    test('devuelve las fallidas a la cola del usuario actual', () async {
      when(() => sync.reintentarFallidas('u1'))
          .thenAnswer((_) async => const Exito(null));
      expect(await ReintentarFallidas(auth, sync)(), isA<Exito<void>>());
    });

    test('sin sesión no está autorizado', () async {
      when(() => auth.usuarioActual).thenReturn(null);
      final resultado = await ReintentarFallidas(auth, sync)();
      expect((resultado as Fallo).failure, isA<NoAutorizadoFailure>());
    });
  });

  group('AdelantarReintentosDeRed', () {
    test('delega para el usuario actual', () async {
      when(() => sync.adelantarReintentosDeRed('u1'))
          .thenAnswer((_) async => const Exito(null));

      expect(await AdelantarReintentosDeRed(auth, sync)(), isA<Exito<void>>());
      verify(() => sync.adelantarReintentosDeRed('u1')).called(1);
    });

    test('sin sesión no está autorizado', () async {
      when(() => auth.usuarioActual).thenReturn(null);
      final resultado = await AdelantarReintentosDeRed(auth, sync)();
      expect((resultado as Fallo).failure, isA<NoAutorizadoFailure>());
    });
  });

  group('ObservarPendientes', () {
    test('emite el contador del repositorio', () async {
      when(() => sync.observarPendientes('u1'))
          .thenAnswer((_) => Stream.fromIterable([1, 2]));
      expect(await ObservarPendientes(auth, sync)().toList(), [1, 2]);
    });

    test('sin sesión emite un único 0', () async {
      when(() => auth.usuarioActual).thenReturn(null);
      expect(await ObservarPendientes(auth, sync)().toList(), [0]);
    });
  });
}
