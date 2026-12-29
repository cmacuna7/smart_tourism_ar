// Cola local: próximo vencimiento (temporizador del disparador, H5), avisos de
// escrituras locales y reactivación de fallidas por autorización (H4).
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_tourism_ar/app/di/observador_ciclo_vida.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/sincronizacion/domain/usecases/obtener_proximo_vencimiento.dart';

import '../../../fakes/datos_prueba.dart';
import '../../../fakes/entorno_bd.dart';
import '../../../fakes/mocks.dart';

void main() {
  late EntornoBd entorno;

  setUp(() async {
    entorno = await EntornoBd.crear(
      atractivos: [
        atractivoPrueba(id: 'atractivo_a'),
        atractivoPrueba(id: 'atractivo_b'),
      ],
    );
  });

  tearDown(() => entorno.cerrar());

  group('proximoVencimiento', () {
    test('sin pendientes es null', () async {
      expect(await entorno.cola.proximoVencimiento('u1'), isNull);
    });

    test('devuelve el menor de las pendientes e ignora las demás', () async {
      final tarde = kAhoraPrueba.add(const Duration(hours: 2));
      await entorno.favoritos.marcar(
        favoritoPrueba(atractivoId: 'atractivo_a', fecha: tarde),
      );
      await entorno.favoritos.marcar(
        favoritoPrueba(atractivoId: 'atractivo_b', fecha: kAhoraPrueba),
      );
      expect(await entorno.cola.proximoVencimiento('u1'), kAhoraPrueba);

      // Ciclo 2 (B-1): la más próxima pasa a en_proceso y SIGUE contando (si su
      // cierre falla, el temporizador debe seguir armado); al completarla,
      // cuenta la siguiente pendiente.
      final reclamada = await entorno.cola.reclamarSiguiente(
        'u1',
        kAhoraPrueba,
      );
      expect(await entorno.cola.proximoVencimiento('u1'), kAhoraPrueba);
      await entorno.cola.completar(reclamada!.id!);

      expect(await entorno.cola.proximoVencimiento('u1'), tarde);
      expect(await entorno.cola.proximoVencimiento('otro'), isNull);
    });
  });

  group('escrituras', () {
    test('una escritura local avisa; completar la cola no', () async {
      var avisos = 0;
      final suscripcion = entorno.cola.escrituras.listen((_) => avisos++);
      await entorno.favoritos.marcar(
        favoritoPrueba(atractivoId: 'atractivo_a'),
      );
      await Future<void>.delayed(Duration.zero);
      expect(avisos, 1);

      final entrada = await entorno.cola.reclamarSiguiente('u1', kAhoraPrueba);
      await entorno.cola.completar(entrada!.id!);
      await Future<void>.delayed(Duration.zero);

      expect(avisos, 1, reason: 'sin bucle con el sincronizador');
      await suscripcion.cancel();
    });
  });

  group('reactivarFallidasRecuperables', () {
    test('solo reactiva las fallidas por autorización del usuario', () async {
      await entorno.favoritos.marcar(
        favoritoPrueba(atractivoId: 'atractivo_a'),
      );
      await entorno.favoritos.marcar(
        favoritoPrueba(atractivoId: 'atractivo_b'),
      );
      final a = await entorno.cola.reclamarSiguiente('u1', kAhoraPrueba);
      final b = await entorno.cola.reclamarSiguiente('u1', kAhoraPrueba);
      await entorno.cola.marcarFallida(
        a!.id!,
        intentos: 1,
        error: const NoAutorizadoFailure().mensaje,
      );
      await entorno.cola.marcarFallida(
        b!.id!,
        intentos: 8,
        error: const DatosInvalidosFailure().mensaje,
      );

      await entorno.cola.reactivarFallidasRecuperables('u1', kAhoraPrueba);

      final filas = await entorno.filas(TablaCola.tabla);
      final porId = {for (final f in filas) f[TablaCola.id]: f};
      expect(porId[a.id]![TablaCola.estado], 'pendiente');
      expect(porId[a.id]![TablaCola.intentos], 0);
      expect(porId[b.id]![TablaCola.estado], 'fallida');
    });
  });

  group('ObtenerProximoVencimiento', () {
    test('sin sesión no está autorizado y con sesión delega', () async {
      final auth = AuthRepositoryMock();
      final sincronizacion = SincronizacionRepositoryMock();
      final caso = ObtenerProximoVencimiento(auth, sincronizacion);
      when(() => auth.usuarioActual).thenReturn(null);
      expect(
        ((await caso()) as Fallo<DateTime?>).failure,
        isA<NoAutorizadoFailure>(),
      );

      when(() => auth.usuarioActual).thenReturn(usuarioPrueba());
      when(() => sincronizacion.proximoVencimiento('u1'))
          .thenAnswer((_) async => Exito<DateTime?>(kAhoraPrueba));

      expect(((await caso()) as Exito<DateTime?>).valor, kAhoraPrueba);
    });
  });

  testWidgets('ObservadorCicloVida avisa solo al volver a primer plano', (
    tester,
  ) async {
    var avisos = 0;
    final observador = ObservadorCicloVida(
      alVolver: () => avisos++,
      alSalir: () {},
    );
    tester.binding.addObserver(observador);
    addTearDown(() => tester.binding.removeObserver(observador));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    expect(avisos, 0);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);

    expect(avisos, 1);
  });
}
