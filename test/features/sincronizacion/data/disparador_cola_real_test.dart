// Ciclo 3: el disparador con la cola SQLite real y el sincronizador real.
// M-1 (red recuperada en segundo plano o con la entrada en vuelo), B-14
// (timeouts agotados y red recuperada) y B-15 (cuota con 100 entradas).
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/sincronizacion/data/politica_reintentos.dart';
import 'package:smart_tourism_ar/features/sincronizacion/data/sincronizador_pendientes.dart';
import 'package:smart_tourism_ar/features/sincronizacion/domain/services/disparador_sincronizacion.dart';

import '../../../fakes/datos_prueba.dart';
import '../../../fakes/despachador_remoto_fake.dart';
import '../../../fakes/entorno_bd.dart';
import '../../../fakes/monitor_conectividad_fake.dart';
import '../../../fakes/reloj_fijo.dart';

void main() {
  late EntornoBd entorno;
  late RelojFijo reloj;
  late DespachadorRemotoFake despachador;
  late SincronizadorPendientes sincronizador;
  late MonitorConectividadFake red;
  late StreamController<dynamic> sesion;
  late DisparadorSincronizacion disparador;

  Future<void> preparar({int atractivos = 2}) async {
    entorno = await EntornoBd.crear(
      atractivos: [
        for (var i = 0; i < atractivos; i++)
          atractivoPrueba(id: 'atractivo_$i'),
      ],
    );
    reloj = RelojFijo();
    despachador = DespachadorRemotoFake();
    sincronizador = SincronizadorPendientes(
      entorno.cola,
      despachador,
      PoliticaReintentos(),
      reloj,
    );
    red = MonitorConectividadFake();
    sesion = StreamController<dynamic>.broadcast();
  }

  void crearDisparador() {
    disparador = DisparadorSincronizacion(
      sesion: sesion.stream.cast(),
      conectividad: red,
      sincronizar: ({required conCatalogo}) async => (
        enviadas: await sincronizador.sincronizar('u1'),
        catalogoRefrescado: true,
      ),
      escrituras: entorno.cola.escrituras,
      proximoVencimiento: () => entorno.cola.proximoVencimiento('u1'),
      reloj: reloj,
      alRecuperarRed: () async {
        sincronizador.olvidarTimeouts();
        await entorno.cola.adelantarReintentosDeRed('u1', reloj.ahoraUtc());
      },
    )..iniciar();
  }

  Future<void> marcar(String id) => entorno.favoritos.marcar(
    favoritoPrueba(atractivoId: id, fecha: reloj.ahoraUtc()),
  );

  Future<void> esperar(Future<bool> Function() condicion) async {
    for (var i = 0; i < 300; i++) {
      if (await condicion()) return;
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    fail('La condición no se cumplió a tiempo');
  }

  Future<bool> colaVacia() async =>
      (await entorno.filas(TablaCola.tabla)).isEmpty;

  tearDown(() async {
    await disparador.detener();
    await sesion.close();
    await entorno.cerrar();
  });

  test('M-1 (a): red recuperada en segundo plano: pausar y reanudar sin '
      'evento de red envía lo que esperaba por un timeout', () async {
    await preparar();
    crearDisparador();
    await marcar('atractivo_0');
    despachador.respuesta = (_) => const Fallo(TiempoAgotadoFailure());
    sesion.add(usuarioPrueba());
    await esperar(() async => despachador.enviados.isNotEmpty);
    await esperar(
      () async => (await entorno.cola.proximoVencimiento('u1')) != null,
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(
      (await entorno.cola.proximoVencimiento('u1'))!.isAfter(reloj.ahoraUtc()),
      isTrue,
      reason: 'el reintento espera por el backoff',
    );

    disparador.pausar();
    despachador.respuesta = (_) => const Exito(null);
    await disparador.reanudar();

    await esperar(colaVacia);
  });

  test('M-1 (b): un evento de red con la entrada en vuelo: al terminar con '
      'timeout la repetición la envía', () async {
    await preparar();
    crearDisparador();
    await marcar('atractivo_0');
    final compuerta = Completer<void>();
    var llamadas = 0;
    despachador
      ..alEnviar = (_) async {
        if (++llamadas == 1) await compuerta.future;
      }
      ..respuesta = (_) => llamadas == 1
          ? const Fallo(TiempoAgotadoFailure())
          : const Exito(null);
    sesion.add(usuarioPrueba());
    await esperar(() async => llamadas == 1);

    red.cambiar(conectado: true);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    compuerta.complete();

    await esperar(colaVacia);
    expect(despachador.enviados, hasLength(2));
  });

  test('B-14: 16 timeouts dejan la entrada fallida; un evento de red la '
      'devuelve a pendiente y la misma instancia la envía', () async {
    await preparar();
    crearDisparador();
    await marcar('atractivo_0');
    despachador.respuesta = (_) => const Fallo(TiempoAgotadoFailure());
    for (var i = 0; i < 2 * kMaxTimeoutsSinGastar; i++) {
      reloj.avanzar(const Duration(hours: 1));
      await sincronizador.sincronizar('u1');
    }
    expect(
      (await entorno.filas(TablaCola.tabla)).single[TablaCola.estado],
      'fallida',
    );

    despachador.respuesta = (_) => const Exito(null);
    sesion.add(usuarioPrueba());
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(despachador.enviados, hasLength(2 * kMaxTimeoutsSinGastar));
    red.cambiar(conectado: true);

    await esperar(colaVacia);
  });

  testWidgets('B-15: cuota con 100 entradas reales: como mucho 1 envío por '
      'pasada y backoff creciente', (tester) async {
    await tester.runAsync(() async {
      await preparar(atractivos: 100);
      for (var i = 0; i < 100; i++) {
        await marcar('atractivo_$i');
      }
    });
    despachador.respuesta = (_) => const Fallo(LimiteDeUsoFailure());
    final instantes = <DateTime>[];
    despachador.alEnviar = (_) async => instantes.add(reloj.ahoraUtc());
    crearDisparador();
    sesion.add(usuarioPrueba());

    for (var s = 0; s < 120; s++) {
      await tester.pump(const Duration(seconds: 5));
      reloj.avanzar(const Duration(seconds: 5));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
    }

    expect(
      despachador.enviados.length,
      inInclusiveRange(5, 9),
      reason: 'un envío por pasada y pocas pasadas en 10 minutos',
    );
    final huecos = [
      for (var i = 1; i < instantes.length; i++)
        instantes[i].difference(instantes[i - 1]),
    ];
    for (var i = 1; i < huecos.length; i++) {
      expect(huecos[i] >= huecos[i - 1], isTrue, reason: 'backoff creciente');
    }
    sesion.add(null);
    await tester.pump();
  });
}
