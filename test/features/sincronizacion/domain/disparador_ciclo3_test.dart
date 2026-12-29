// Ciclo 3: catálogo solo si se refrescó (B-9), escritura sin catálogo y
// `reanudar` solo desde segundo plano (B-10), petición durante la
// reprogramación (B-11), pausa durante una pasada (B-12) y reintento al suelo
// tras un fallo al leer la cola o sin red (B-13). Reloj simulado con
// `tester.pump`.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/domain/puertos/monitor_conectividad.dart';
import 'package:smart_tourism_ar/features/auth/domain/entities/usuario.dart';
import 'package:smart_tourism_ar/features/sincronizacion/domain/services/disparador_sincronizacion.dart';

import '../../../fakes/datos_prueba.dart';
import '../../../fakes/reloj_fijo.dart';

final class _Red implements MonitorConectividad {
  bool conectado = true;

  @override
  Future<bool> get hayConexion async => conectado;

  @override
  Stream<bool> observarConexion() => const Stream<bool>.empty();
}

void main() {
  late StreamController<Usuario?> sesion;
  late StreamController<void> escrituras;
  late _Red red;
  late RelojFijo reloj;
  late List<bool> pasadas;
  late bool catalogoRefrescado;
  late Future<void> Function() alPasar;
  late Future<DateTime?> Function() proximo;
  late DisparadorSincronizacion disparador;

  setUp(() {
    sesion = StreamController<Usuario?>.broadcast();
    escrituras = StreamController<void>.broadcast();
    red = _Red();
    reloj = RelojFijo();
    pasadas = [];
    catalogoRefrescado = true;
    alPasar = () async {};
    proximo = () async => reloj.ahoraUtc().subtract(const Duration(hours: 1));
  });

  tearDown(() async {
    await sesion.close();
    await escrituras.close();
  });

  /// Se crea dentro de `testWidgets` para usar el reloj simulado.
  Future<void> abrir(WidgetTester tester) async {
    disparador = DisparadorSincronizacion(
      sesion: sesion.stream,
      conectividad: red,
      escrituras: escrituras.stream,
      sincronizar: ({required conCatalogo}) async {
        pasadas.add(conCatalogo);
        await alPasar();
        return (enviadas: 0, catalogoRefrescado: catalogoRefrescado);
      },
      proximoVencimiento: () => proximo(),
      reloj: reloj,
    )..iniciar();
    addTearDown(disparador.detener);
    sesion.add(usuarioPrueba());
    await tester.pump();
    await tester.pump();
  }

  Future<void> cerrar(WidgetTester tester) async {
    sesion.add(null);
    await tester.pump();
  }

  testWidgets('B-9: si el refresco del catálogo falla, el siguiente disparo '
      'lo vuelve a pedir', (tester) async {
    catalogoRefrescado = false;
    await abrir(tester);
    expect(pasadas, [true]);

    await tester.pump(const Duration(seconds: 11));
    await tester.pump();

    expect(pasadas, [true, true]);
    await cerrar(tester);
  });

  testWidgets('B-9: con el refresco correcto el siguiente disparo no lo '
      'pide', (tester) async {
    await abrir(tester);

    await tester.pump(const Duration(seconds: 11));
    await tester.pump();

    expect(pasadas, [true, false]);
    await cerrar(tester);
  });

  testWidgets('B-10: la escritura local no pide catálogo', (tester) async {
    await abrir(tester);

    escrituras.add(null);
    await tester.pump();
    await tester.pump();

    expect(pasadas, [true, false]);
    await cerrar(tester);
  });

  testWidgets('B-10: reanudar sin haber pausado no lanza ninguna pasada', (
    tester,
  ) async {
    await abrir(tester);

    await disparador.reanudar();

    expect(pasadas, [true]);
    await cerrar(tester);
  });

  testWidgets('B-11: una petición durante la reprogramación se repite', (
    tester,
  ) async {
    final compuerta = Completer<DateTime?>();
    var lecturas = 0;
    proximo = () {
      lecturas++;
      return lecturas == 1 ? compuerta.future : Future.value();
    };
    await abrir(tester);
    expect(pasadas, hasLength(1));

    unawaited(disparador.solicitar());
    await tester.pump();
    compuerta.complete(null);
    await tester.pump();
    await tester.pump();

    expect(pasadas, hasLength(2));
    await cerrar(tester);
  });

  testWidgets('B-12: pausar durante una pasada impide la repetición', (
    tester,
  ) async {
    final compuerta = Completer<void>();
    alPasar = () => compuerta.future;
    await abrir(tester);
    expect(pasadas, hasLength(1));

    unawaited(disparador.solicitar());
    disparador.pausar();
    compuerta.complete();
    await tester.pump();
    await tester.pump();

    expect(pasadas, hasLength(1));
    await cerrar(tester);
  });

  testWidgets('B-13: si falla la lectura de la cola, se reintenta al suelo '
      'del backoff', (tester) async {
    var lecturas = 0;
    proximo = () async {
      lecturas++;
      if (lecturas == 1) throw StateError('cola ilegible');
      return null;
    };
    await abrir(tester);
    expect(pasadas, hasLength(1));

    await tester.pump(const Duration(seconds: 11));
    await tester.pump();

    expect(pasadas, hasLength(2));
    await cerrar(tester);
  });

  testWidgets('B-13: sin red al vencer el temporizador se vuelve a '
      'programar y se sincroniza al volver la red', (tester) async {
    await abrir(tester);
    red.conectado = false;

    await tester.pump(const Duration(seconds: 11));
    await tester.pump();
    expect(pasadas, hasLength(1), reason: 'sin red no se sincroniza');
    red.conectado = true;
    await tester.pump(const Duration(seconds: 25));
    await tester.pump();

    expect(pasadas.length, greaterThan(1));
    await cerrar(tester);
  });
}
