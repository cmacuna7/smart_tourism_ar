import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_tourism_ar/core/data/plataforma/monitor_conectividad_plus.dart';

class _ConnectivityMock extends Mock implements Connectivity {}

void main() {
  late _ConnectivityMock conectividad;
  late MonitorConectividadPlus monitor;

  setUp(() {
    conectividad = _ConnectivityMock();
    monitor = MonitorConectividadPlus(conectividad);
  });

  test('hayConexion es true con wifi o móvil y false con none', () async {
    when(() => conectividad.checkConnectivity())
        .thenAnswer((_) async => [ConnectivityResult.wifi]);
    expect(await monitor.hayConexion, isTrue);

    when(() => conectividad.checkConnectivity())
        .thenAnswer((_) async => [ConnectivityResult.none]);
    expect(await monitor.hayConexion, isFalse);
  });

  test('observarConexion traduce y elimina repetidos; un cambio de transporte '
      'se vuelve a emitir (H5)', () async {
    final controlador = StreamController<List<ConnectivityResult>>();
    when(() => conectividad.onConnectivityChanged)
        .thenAnswer((_) => controlador.stream);

    final recibidos = <bool>[];
    final suscripcion = monitor.observarConexion().listen(recibidos.add);
    controlador
      ..add([ConnectivityResult.none])
      ..add([ConnectivityResult.none])
      ..add([ConnectivityResult.mobile])
      ..add([ConnectivityResult.mobile, ConnectivityResult.wifi]);
    await Future<void>.delayed(Duration.zero);
    await suscripcion.cancel();
    await controlador.close();

    // Corrección de expectativa H5: antes `distinct` sobre el bool ocultaba
    // wifi -> datos móviles (otra red, quizá con salida).
    expect(recibidos, [false, true, true]);
  });
}
