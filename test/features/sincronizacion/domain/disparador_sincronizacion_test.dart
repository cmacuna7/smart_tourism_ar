// Disparador de sincronización: sesión, reconexión y petición explícita.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/domain/puertos/monitor_conectividad.dart';
import 'package:smart_tourism_ar/core/logging/registro.dart';
import 'package:smart_tourism_ar/features/auth/domain/entities/usuario.dart';
import 'package:smart_tourism_ar/features/sincronizacion/domain/services/disparador_sincronizacion.dart';

import '../../../fakes/datos_prueba.dart';
import '../../../fakes/monitor_conectividad_fake.dart';
import '../../../fakes/reloj_fijo.dart';

/// Adapta una tarea sin resultado: cuenta como "envió algo".
TareaSincronizacion _envolver(Future<void> Function() tarea) =>
    ({required conCatalogo}) async {
      await tarea();
      return (enviadas: 1, catalogoRefrescado: true);
    };

Future<void> _turno() => Future<void>.delayed(Duration.zero);

/// Red cuya comprobación `hayConexion` queda en espera hasta [liberar].
final class _RedBloqueable implements MonitorConectividad {
  final Completer<bool> _respuesta = Completer<bool>();

  void liberar({required bool conectado}) => _respuesta.complete(conectado);

  @override
  Future<bool> get hayConexion => _respuesta.future;

  @override
  Stream<bool> observarConexion() => const Stream<bool>.empty();
}

void main() {
  late StreamController<Usuario?> sesion;
  late MonitorConectividadFake red;
  late int llamadas;
  late Future<void> Function() tarea;
  late DisparadorSincronizacion disparador;

  setUp(() {
    sesion = StreamController<Usuario?>.broadcast();
    red = MonitorConectividadFake();
    llamadas = 0;
    tarea = () async => llamadas++;
    disparador = DisparadorSincronizacion(
      sesion: sesion.stream,
      conectividad: red,
      sincronizar: _envolver(() => tarea()),
    );
  });

  tearDown(() async {
    await disparador.detener();
    await sesion.close();
  });

  test('sin sesión no sincroniza', () async {
    disparador.iniciar();
    sesion.add(null);
    await _turno();

    await disparador.solicitar();

    expect(llamadas, 0);
  });

  test('al abrir sesión con red sincroniza una vez', () async {
    disparador.iniciar();

    sesion.add(usuarioPrueba());
    await _turno();
    await _turno();

    expect(llamadas, 1);
  });

  test('al abrir sesión sin red no sincroniza', () async {
    red.cambiar(conectado: false);
    disparador.iniciar();

    sesion.add(usuarioPrueba());
    await _turno();
    await _turno();

    expect(llamadas, 0);
  });

  test('al recuperar la red sincroniza', () async {
    disparador.iniciar();
    red.cambiar(conectado: false);
    sesion.add(usuarioPrueba());
    await _turno();
    await _turno();

    red.cambiar(conectado: true);
    await _turno();
    await _turno();

    expect(llamadas, 1);
  });

  test('perder la red no dispara', () async {
    disparador.iniciar();
    sesion.add(usuarioPrueba());
    await _turno();
    await _turno();

    red.cambiar(conectado: false);
    await _turno();

    expect(llamadas, 1);
  });

  test('una petición durante una tarea se atiende después, en serie (H5; '
      'corrección de expectativa: antes se descartaba)', () async {
    final liberar = Completer<void>();
    var simultaneas = 0;
    var maximoSimultaneas = 0;
    tarea = () async {
      llamadas++;
      simultaneas++;
      maximoSimultaneas = simultaneas > maximoSimultaneas
          ? simultaneas
          : maximoSimultaneas;
      if (llamadas == 1) await liberar.future;
      simultaneas--;
    };
    disparador.iniciar();
    sesion.add(usuarioPrueba());
    await _turno();
    await _turno();
    expect(llamadas, 1);

    await disparador.solicitar();
    expect(llamadas, 1, reason: 'no lanza otra tarea mientras hay una');

    liberar.complete();
    await _turno();
    await _turno();

    expect(llamadas, 2);
    expect(maximoSimultaneas, 1);
  });

  test(
    'dos solicitar con la comprobación de red bloqueada lanzan una sola '
    'tarea (la marca de en curso se activa antes del primer await)',
    () async {
      final bloqueada = _RedBloqueable();
      final otro = DisparadorSincronizacion(
        sesion: sesion.stream,
        conectividad: bloqueada,
        sincronizar: _envolver(() => tarea()),
      )..iniciar();
      addTearDown(otro.detener);
      sesion.add(usuarioPrueba());
      await _turno();

      final primera = otro.solicitar();
      final segunda = otro.solicitar();
      bloqueada.liberar(conectado: true);
      await Future.wait([primera, segunda]);
      await _turno();

      expect(llamadas, 1);
    },
  );

  test('un fallo de la tarea no se propaga y se puede reintentar', () async {
    final avisos = <String>[];
    final previo = Registro.sumidero;
    Registro.sumidero = (m, {required nivel, nombre = ''}) => avisos.add(m);
    addTearDown(() => Registro.sumidero = previo);
    tarea = () async {
      llamadas++;
      throw StateError('correo=a@b.c');
    };
    disparador.iniciar();
    sesion.add(usuarioPrueba());
    await _turno();
    await _turno();

    await disparador.solicitar();

    expect(llamadas, 2);
    expect(avisos.join(), isNot(contains('a@b.c')));
  });

  test('cerrar la sesión deja de reaccionar a la red', () async {
    disparador.iniciar();
    sesion.add(usuarioPrueba());
    await _turno();
    await _turno();
    sesion.add(null);
    await _turno();

    red.cambiar(conectado: true);
    await _turno();
    await _turno();

    expect(llamadas, 1);
  });

  test('iniciar es idempotente y detener corta las suscripciones', () async {
    disparador
      ..iniciar()
      ..iniciar();
    sesion.add(usuarioPrueba());
    await _turno();
    await _turno();
    expect(llamadas, 1);

    await disparador.detener();
    sesion.add(usuarioPrueba());
    await _turno();
    await _turno();

    expect(llamadas, 1);
  });

  test(
    'un error en el stream de red se registra y no rompe el disparador',
    () async {
      final avisos = <String>[];
      final previo = Registro.sumidero;
      Registro.sumidero = (m, {required nivel, nombre = ''}) => avisos.add(m);
      addTearDown(() => Registro.sumidero = previo);
      final controlador = StreamController<bool>();
      final otro = DisparadorSincronizacion(
        sesion: sesion.stream,
        conectividad: _RedConStream(controlador.stream),
        sincronizar: _envolver(() => tarea()),
      )..iniciar();
      addTearDown(otro.detener);
      sesion.add(usuarioPrueba());
      await _turno();
      await _turno();

      controlador.addError(StateError('x'));
      await _turno();
      controlador.add(true);
      await _turno();
      await _turno();

      expect(avisos.join(), contains('red_con_error'));
      expect(llamadas, 2);
      await controlador.close();
    },
  );

  test('una escritura local pide sincronizar', () async {
    final escrituras = StreamController<void>.broadcast();
    final otro = DisparadorSincronizacion(
      sesion: sesion.stream,
      conectividad: red,
      sincronizar: _envolver(() => tarea()),
      escrituras: escrituras.stream,
    )..iniciar();
    addTearDown(otro.detener);
    sesion.add(usuarioPrueba());
    await _turno();
    await _turno();
    expect(llamadas, 1);

    escrituras.add(null);
    await _turno();
    await _turno();

    expect(llamadas, 2);
    await escrituras.close();
  });

  group('temporizador al próximo reintento', () {
    late RelojFijo reloj;
    late DateTime? proximo;

    DisparadorSincronizacion crear() => DisparadorSincronizacion(
      sesion: sesion.stream,
      conectividad: red,
      sincronizar: _envolver(() => tarea()),
      proximoVencimiento: () async => proximo,
      reloj: reloj,
    )..iniciar();

    setUp(() {
      reloj = RelojFijo();
      proximo = null;
    });

    testWidgets('dispara al vencer y mantiene un único temporizador', (
      tester,
    ) async {
      proximo = reloj.ahoraUtc().add(const Duration(seconds: 30));
      final otro = crear();
      addTearDown(otro.detener);
      sesion.add(usuarioPrueba());
      await tester.pump();
      await tester.pump();
      expect(llamadas, 1);

      // Más tareas reprograman el mismo temporizador (no se acumulan).
      await otro.solicitar();
      await otro.solicitar();
      expect(llamadas, 3);
      proximo = null;

      await tester.pump(const Duration(seconds: 31));
      await tester.pump();
      await tester.pump();

      expect(llamadas, 4, reason: 'solo el último temporizador dispara');
    });

    testWidgets('sin pendientes no hay temporizador', (tester) async {
      final otro = crear();
      addTearDown(otro.detener);
      sesion.add(usuarioPrueba());
      await tester.pump();
      await tester.pump();

      await tester.pump(const Duration(minutes: 10));

      expect(llamadas, 1);
    });

    testWidgets('cerrar la sesión cancela el temporizador', (tester) async {
      proximo = reloj.ahoraUtc().add(const Duration(seconds: 30));
      final otro = crear();
      addTearDown(otro.detener);
      sesion.add(usuarioPrueba());
      await tester.pump();
      await tester.pump();

      sesion.add(null);
      await tester.pump();
      await tester.pump(const Duration(minutes: 1));

      expect(llamadas, 1);
    });

    testWidgets('un vencimiento ya pasado espera al menos el mínimo', (
      tester,
    ) async {
      proximo = reloj.ahoraUtc().subtract(const Duration(hours: 1));
      final otro = crear();
      addTearDown(otro.detener);
      sesion.add(usuarioPrueba());
      await tester.pump();
      await tester.pump();
      expect(llamadas, 1);

      await tester.pump(kEsperaMinimaTemporizador - const Duration(seconds: 1));
      expect(llamadas, 1);
      proximo = null;
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();

      expect(llamadas, 2);
    });
  });
}

final class _RedConStream implements MonitorConectividad {
  _RedConStream(this._flujo);

  final Stream<bool> _flujo;

  @override
  Future<bool> get hayConexion async => true;

  @override
  Stream<bool> observarConexion() => _flujo;
}
