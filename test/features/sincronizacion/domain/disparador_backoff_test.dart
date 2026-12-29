// Ciclo 2: backoff global del temporizador (N-1), catálogo solo cada cierto
// tiempo en los disparos del temporizador, adelanto al recuperar la red (N-2) y
// pausa en segundo plano (S-13). Reloj y temporizadores simulados con
// `tester.pump`.
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/app/di/observador_ciclo_vida.dart';
import 'package:smart_tourism_ar/features/auth/domain/entities/usuario.dart';
import 'package:smart_tourism_ar/features/sincronizacion/domain/services/disparador_sincronizacion.dart';

import '../../../fakes/datos_prueba.dart';
import '../../../fakes/monitor_conectividad_fake.dart';
import '../../../fakes/reloj_fijo.dart';

void main() {
  late StreamController<Usuario?> sesion;
  late MonitorConectividadFake red;
  late RelojFijo reloj;
  late List<bool> pasadas;
  late int Function() enviadasPorPasada;
  late int alRecuperarRed;
  late DisparadorSincronizacion disparador;

  setUp(() {
    sesion = StreamController<Usuario?>.broadcast();
    red = MonitorConectividadFake();
    reloj = RelojFijo();
    pasadas = [];
    enviadasPorPasada = () => 0;
    alRecuperarRed = 0;
  });

  /// Se crea dentro del cuerpo de `testWidgets` para que sus temporizadores y
  /// flujos usen el reloj simulado.
  void crear() {
    disparador = DisparadorSincronizacion(
      sesion: sesion.stream,
      conectividad: red,
      sincronizar: ({required conCatalogo}) async {
        pasadas.add(conCatalogo);
        return (enviadas: enviadasPorPasada(), catalogoRefrescado: true);
      },
      // Siempre vencido: el suelo del backoff es lo único que espacia.
      proximoVencimiento: () async =>
          reloj.ahoraUtc().subtract(const Duration(hours: 1)),
      reloj: reloj,
      alRecuperarRed: () async => alRecuperarRed++,
    )..iniciar();
    addTearDown(disparador.detener);
  }

  tearDown(() => sesion.close());

  Future<void> abrirSesion(WidgetTester tester) async {
    crear();
    sesion.add(usuarioPrueba());
    await tester.pump();
    await tester.pump();
  }

  /// Cierra la sesión: cancela el temporizador pendiente antes de que el
  /// banco de pruebas verifique que no quedan temporizadores.
  Future<void> cerrar(WidgetTester tester) async {
    sesion.add(null);
    await tester.pump();
  }

  Future<void> transcurrir(WidgetTester tester, Duration total) async {
    for (var s = 0; s < total.inSeconds; s++) {
      await tester.pump(const Duration(seconds: 1));
      reloj.avanzar(const Duration(seconds: 1));
    }
  }

  group('N-1: backoff global', () {
    // La cuota con 100 entradas reales está en disparador_cola_real_test.dart.
    for (final caso in ['Tarea sin envíos (p. ej. SinConexion)']) {
      testWidgets('$caso: en 10 minutos hay unas 7 pasadas, no ~120', (
        tester,
      ) async {
        await abrirSesion(tester);

        await transcurrir(tester, const Duration(minutes: 10));

        expect(pasadas.length, inInclusiveRange(5, 9));
        await cerrar(tester);
      });
    }

    testWidgets('los disparos del temporizador no refrescan el catálogo '
        'antes de 15 minutos', (tester) async {
      await abrirSesion(tester);
      expect(pasadas, [true], reason: 'la primera pasada sí refresca');

      await transcurrir(tester, const Duration(minutes: 10));

      expect(pasadas.skip(1), everyElement(isFalse));
      await cerrar(tester);
    });

    testWidgets('pasados 15 minutos un disparo del temporizador refresca '
        'el catálogo', (tester) async {
      await abrirSesion(tester);

      await transcurrir(tester, const Duration(minutes: 16));

      expect(pasadas.skip(1).any((c) => c), isTrue);
      await cerrar(tester);
    });

    testWidgets('enviar algo reinicia el backoff', (tester) async {
      await abrirSesion(tester);
      await transcurrir(tester, const Duration(minutes: 5));
      final antes = pasadas.length;

      enviadasPorPasada = () => 1;
      await transcurrir(tester, const Duration(minutes: 3));
      await transcurrir(tester, const Duration(minutes: 1));

      // Con envíos el suelo vuelve a 5 s: muchas pasadas en 4 minutos.
      expect(pasadas.length - antes, greaterThan(20));
      await cerrar(tester);
    });

    testWidgets('un evento (solicitar) reinicia el backoff', (tester) async {
      await abrirSesion(tester);
      await transcurrir(tester, const Duration(minutes: 5));

      await disparador.solicitar();
      final tras = pasadas.length;
      await transcurrir(tester, const Duration(seconds: 12));

      expect(pasadas.length - tras, 1, reason: 'suelo de 10 s tras 1 pasada');
      await cerrar(tester);
    });

    testWidgets('al recuperar la red se adelantan los reintentos y se '
        'sincroniza', (tester) async {
      await abrirSesion(tester);
      final antes = pasadas.length;

      red.cambiar(conectado: true);
      await tester.pump();
      await tester.pump();

      expect(alRecuperarRed, 1);
      expect(pasadas.length, antes + 1);
      await cerrar(tester);
    });
  });

  group('S-13: segundo plano', () {
    testWidgets('pausar cancela el temporizador y no sincroniza; reanudar '
        'sincroniza', (tester) async {
      await abrirSesion(tester);
      disparador.pausar();
      final antes = pasadas.length;

      await transcurrir(tester, const Duration(minutes: 10));
      await disparador.solicitar();
      expect(pasadas.length, antes, reason: 'nada en segundo plano');

      await disparador.reanudar();
      expect(pasadas.length, antes + 1);
      await cerrar(tester);
    });

    testWidgets('ObservadorCicloVida: paused y hidden salen; resumed vuelve', (
      tester,
    ) async {
      crear();
      var salidas = 0;
      var vueltas = 0;
      final observador = ObservadorCicloVida(
        alVolver: () => vueltas++,
        alSalir: () => salidas++,
      );
      tester.binding.addObserver(observador);
      addTearDown(() => tester.binding.removeObserver(observador));

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);

      expect(salidas, 2);
      expect(vueltas, 1);
    });
  });
}
