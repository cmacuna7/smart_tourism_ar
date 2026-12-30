import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/adaptadores/narrador_voz.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/adaptadores/narrador_voz_flutter_tts.dart';

const MethodChannel _canal = MethodChannel('flutter_tts');

/// Simula el motor nativo de `flutter_tts` y registra las llamadas.
class _MotorSimulado {
  List<String> idiomasDisponibles = ['es-ES'];
  Object motores = ['com.google.android.tts'];
  Object? respuestaSpeak = 1;
  bool motoresLanzan = false;
  Completer<void>? compuertaMotores;
  final List<MethodCall> llamadas = [];

  Future<Object?> manejar(MethodCall llamada) async {
    llamadas.add(llamada);
    switch (llamada.method) {
      case 'getEngines':
        await compuertaMotores?.future;
        if (motoresLanzan) throw PlatformException(code: 'sin_motor');
        return motores;
      case 'isLanguageAvailable':
        return idiomasDisponibles.contains(llamada.arguments);
      case 'speak':
        return respuestaSpeak;
      default:
        return 1;
    }
  }

  List<String> get metodos => [for (final l in llamadas) l.method];

  Object? argumentosDe(String metodo) =>
      llamadas.lastWhere((l) => l.method == metodo).arguments;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final mensajero =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late _MotorSimulado motor;
  late NarradorVozFlutterTts narrador;
  late List<EstadoNarracion> estados;
  late StreamSubscription<EstadoNarracion> suscripcion;

  NarradorVozFlutterTts crear({int? sdk = 33}) =>
      NarradorVozFlutterTts(tts: FlutterTts(), lectorNivelSdk: () async => sdk);

  setUp(() {
    motor = _MotorSimulado();
    mensajero.setMockMethodCallHandler(_canal, motor.manejar);
    narrador = crear();
    estados = [];
    suscripcion = narrador.estado.listen(estados.add);
  });

  tearDown(() async {
    await suscripcion.cancel();
    await narrador.liberar();
    mensajero.setMockMethodCallHandler(_canal, null);
  });

  /// Entrega un evento del motor nativo hacia Dart.
  Future<void> evento(String nombre, [Object? argumentos]) async {
    await mensajero.handlePlatformMessage(
      _canal.name,
      _canal.codec.encodeMethodCall(MethodCall(nombre, argumentos)),
      (_) {},
    );
    await pumpEventQueue();
  }

  group('hablar', () {
    test('usa español de España si no hay español de Ecuador', () async {
      final fallo = await narrador.hablar('Hola Quito');

      expect(fallo, isNull);
      expect(motor.argumentosDe('setLanguage'), 'es-ES');
      expect(motor.argumentosDe('speak'), isNotNull);
    });

    test('prefiere es-EC cuando está disponible', () async {
      motor.idiomasDisponibles = ['es-EC', 'es-ES'];

      await narrador.hablar('Hola');

      expect(motor.argumentosDe('setLanguage'), 'es-EC');
    });

    test('cae al español genérico "es"', () async {
      motor.idiomasDisponibles = ['es'];

      await narrador.hablar('Hola');

      expect(motor.argumentosDe('setLanguage'), 'es');
    });

    test('fija una velocidad moderada', () async {
      await narrador.hablar('Hola');

      expect(motor.argumentosDe('setSpeechRate'), kVelocidadNarracion);
    });

    test('RF-05-E03: sin voz en español devuelve sinVoz y no habla', () async {
      motor.idiomasDisponibles = ['en-US'];

      final fallo = await narrador.hablar('Hola');

      expect(fallo, FalloNarracion.sinVoz);
      await pumpEventQueue();
      expect(motor.metodos, isNot(contains('speak')));
      expect(estados.last, EstadoNarracion.error);
    });

    test('sin motor TTS (lista vacía) devuelve sinMotor', () async {
      motor.motores = <String>[];

      expect(await narrador.hablar('Hola'), FalloNarracion.sinMotor);
    });

    test(
      'si el plugin lanza al consultar los motores devuelve sinMotor',
      () async {
        motor.motoresLanzan = true;

        expect(await narrador.hablar('Hola'), FalloNarracion.sinMotor);
      },
    );

    test('un speak rechazado por el motor devuelve fallo', () async {
      motor.respuestaSpeak = 0;

      expect(await narrador.hablar('Hola'), FalloNarracion.fallo);
    });

    test('prepara el motor una sola vez', () async {
      await narrador.hablar('Uno');
      await narrador.hablar('Dos');

      expect(motor.metodos.where((m) => m == 'getEngines'), hasLength(1));
      expect(motor.metodos.where((m) => m == 'speak'), hasLength(2));
    });

    test(
      'A1: liberar durante la preparación impide que suene la voz',
      () async {
        motor.compuertaMotores = Completer<void>();

        final habla = narrador.hablar('Hola');
        await pumpEventQueue();
        await narrador.liberar();
        motor.compuertaMotores!.complete();
        final fallo = await habla;

        expect(fallo, FalloNarracion.fallo);
        expect(motor.metodos, isNot(contains('speak')));
      },
    );

    test(
      'sin voz no se cachea: si se instala después, vuelve a probar',
      () async {
        motor.idiomasDisponibles = ['en-US'];
        expect(await narrador.hablar('Hola'), FalloNarracion.sinVoz);

        motor.idiomasDisponibles = ['es-ES'];

        expect(await narrador.hablar('Hola'), isNull);
        expect(motor.metodos, contains('speak'));
      },
    );

    test('tras un fallo de preparación puede reintentar', () async {
      motor.motoresLanzan = true;
      await narrador.hablar('Hola');

      motor.motoresLanzan = false;

      expect(await narrador.hablar('Hola'), isNull);
    });
  });

  group('eventos del motor', () {
    test('traduce inicio, pausa, continuación y fin a estados', () async {
      await narrador.hablar('Hola');

      await evento('speak.onStart');
      await evento('speak.onPause');
      await evento('speak.onContinue');
      await evento('speak.onComplete');

      expect(estados, [
        EstadoNarracion.narrando,
        EstadoNarracion.pausado,
        EstadoNarracion.narrando,
        EstadoNarracion.inactivo,
      ]);
    });

    test('cancelación vuelve a inactivo y error a error', () async {
      await narrador.hablar('Hola');

      await evento('speak.onCancel');
      await evento('speak.onError', 'detalle interno');

      expect(estados, [EstadoNarracion.inactivo, EstadoNarracion.error]);
    });
  });

  group('controles', () {
    test('pausar invoca pause', () async {
      await narrador.pausar();

      expect(motor.metodos, contains('pause'));
    });

    test('reanudar vuelve a pedir el mismo texto al motor', () async {
      await narrador.hablar('Texto largo');
      motor.llamadas.clear();

      await narrador.reanudar();

      expect(motor.metodos, ['speak']);
    });

    test('reanudar sin haber hablado no hace nada', () async {
      await narrador.reanudar();

      expect(motor.llamadas, isEmpty);
    });

    test('detener invoca stop y emite inactivo', () async {
      await narrador.detener();
      await pumpEventQueue();

      expect(motor.metodos, contains('stop'));
      expect(estados, [EstadoNarracion.inactivo]);
    });

    test('los errores del plugin al detener o pausar no escapan', () async {
      mensajero.setMockMethodCallHandler(_canal, (_) async {
        throw PlatformException(code: 'fallo');
      });

      await narrador.pausar();
      await narrador.detener();
    });
  });

  group('admitePausa (A-12)', () {
    test('API 26 o superior admite pausa', () async {
      expect(await crear(sdk: 26).admitePausa(), isTrue);
      expect(await crear().admitePausa(), isTrue);
    });

    test('API 24-25 no admite pausa', () async {
      expect(await crear(sdk: 25).admitePausa(), isFalse);
      expect(await crear(sdk: 24).admitePausa(), isFalse);
    });

    test('si no se conoce el nivel de API se degrada (sin pausa)', () async {
      expect(await crear(sdk: null).admitePausa(), isFalse);
    });

    test('se calcula una sola vez', () async {
      var lecturas = 0;
      final n = NarradorVozFlutterTts(
        tts: FlutterTts(),
        lectorNivelSdk: () async {
          lecturas++;
          return 30;
        },
      );

      await n.admitePausa();
      await n.admitePausa();

      expect(lecturas, 1);
    });

    test('leerNivelSdkAndroid fuera de Android devuelve null', () async {
      expect(await leerNivelSdkAndroid(), isNull);
    });
  });

  group('liberar', () {
    test('detiene el motor, cierra el stream y ya no emite', () async {
      await narrador.hablar('Hola');
      final cerrado = Completer<void>();
      final propia = narrador.estado.listen(null, onDone: cerrado.complete);

      await narrador.liberar();
      await cerrado.future;
      await evento('speak.onStart');

      expect(motor.metodos, contains('stop'));
      expect(estados, isNot(contains(EstadoNarracion.narrando)));
      await propia.cancel();
    });

    test('es idempotente y hablar después devuelve fallo', () async {
      await narrador.liberar();
      await narrador.liberar();

      expect(await narrador.hablar('Hola'), FalloNarracion.fallo);
    });
  });
}
