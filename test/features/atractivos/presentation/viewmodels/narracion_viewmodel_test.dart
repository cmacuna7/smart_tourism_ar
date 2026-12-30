import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/adaptadores/narrador_voz.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/viewmodels/atractivos_dependencias.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/viewmodels/estado_control_narracion.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/viewmodels/narracion_viewmodel.dart';

import '../../../../fakes/narrador_voz_fake.dart';

void main() {
  const id = 'basilica_voto';
  late NarradorVozFake narrador;
  late ProviderContainer contenedor;
  late ProviderSubscription<EstadoControlNarracion> suscripcion;

  void iniciar({bool pausa = true, FalloNarracion? fallo}) {
    narrador = NarradorVozFake(pausaSoportada: pausa, fallo: fallo);
    contenedor = ProviderContainer(
      overrides: [narradorVozProvider.overrideWith((ref) => narrador)],
    );
    suscripcion = contenedor.listen(narracionViewModelProvider(id), (_, _) {});
  }

  tearDown(() => contenedor.dispose());

  EstadoControlNarracion estado() => suscripcion.read();
  NarracionViewModel vm() =>
      contenedor.read(narracionViewModelProvider(id).notifier);

  group('NarracionViewModel', () {
    test('estado inicial: inactivo y sin aviso', () {
      iniciar();

      expect(estado().fase, EstadoNarracion.inactivo);
      expect(estado().aviso, isNull);
    });

    test('RF-05-E01: reproducir lee el texto y pasa a narrando', () async {
      iniciar();

      await vm().reproducir('Texto de la basílica');
      await pumpEventQueue();

      expect(narrador.textosHablados, ['Texto de la basílica']);
      expect(estado().fase, EstadoNarracion.narrando);
    });

    test('un segundo "Escuchar" mientras narra se ignora', () async {
      iniciar();
      await vm().reproducir('Texto');

      await vm().reproducir('Texto');

      expect(narrador.textosHablados, hasLength(1));
    });

    test('RF-05-E02: pausar, reanudar y detener', () async {
      iniciar();
      await vm().reproducir('Texto');
      await pumpEventQueue();

      await vm().pausar();
      await pumpEventQueue();
      expect(estado().fase, EstadoNarracion.pausado);
      expect(narrador.pausas, 1);

      await vm().reanudar();
      await pumpEventQueue();
      expect(estado().fase, EstadoNarracion.narrando);
      expect(narrador.reanudaciones, 1);

      await vm().detener();
      await pumpEventQueue();
      expect(estado().fase, EstadoNarracion.inactivo);
    });

    test('pausar o reanudar fuera de su estado no hace nada', () async {
      iniciar();

      await vm().pausar();
      await vm().reanudar();

      expect(narrador.pausas, 0);
      expect(narrador.reanudaciones, 0);
    });

    test('A-12: en API 24-25 pausar se degrada a detener con aviso', () async {
      iniciar(pausa: false);
      await vm().reproducir('Texto');
      await pumpEventQueue();

      await vm().pausar();
      await pumpEventQueue();

      expect(narrador.pausas, 0);
      expect(narrador.detenciones, 1);
      expect(estado().fase, EstadoNarracion.inactivo);
      expect(estado().aviso, AvisoNarracion.pausaNoDisponible);
    });

    test(
      'el aviso de pausa degradada se limpia al volver a escuchar',
      () async {
        iniciar(pausa: false);
        await vm().reproducir('Texto');
        await vm().pausar();
        await pumpEventQueue();

        await vm().reproducir('Texto');
        await pumpEventQueue();

        expect(estado().aviso, isNull);
        expect(estado().fase, EstadoNarracion.narrando);
      },
    );

    test('RF-05-E03: sin voz en español deja el aviso y no narra', () async {
      iniciar(fallo: FalloNarracion.sinVoz);

      await vm().reproducir('Texto');
      await pumpEventQueue();

      expect(estado().aviso, AvisoNarracion.sinVoz);
      expect(estado().fase, EstadoNarracion.error);
    });

    test('sin motor de voz: aviso propio', () async {
      iniciar(fallo: FalloNarracion.sinMotor);

      await vm().reproducir('Texto');

      expect(estado().aviso, AvisoNarracion.sinMotor);
    });

    test('fallo genérico del motor: aviso de error', () async {
      iniciar(fallo: FalloNarracion.fallo);

      await vm().reproducir('Texto');

      expect(estado().aviso, AvisoNarracion.error);
    });

    test(
      'un error del motor durante la lectura deja el aviso de error',
      () async {
        iniciar();
        await vm().reproducir('Texto');

        narrador.emitir(EstadoNarracion.error);
        await pumpEventQueue();

        expect(estado().aviso, AvisoNarracion.error);
      },
    );

    test(
      'RF-05-E04: texto vacío no llama al motor (la página lo explica)',
      () async {
        iniciar();

        await vm().reproducir('   ');

        expect(narrador.textosHablados, isEmpty);
        expect(estado().aviso, isNull);
        expect(estado().fase, EstadoNarracion.inactivo);
      },
    );

    test(
      'doble toque antes de onStart: la segunda llamada se ignora',
      () async {
        iniciar();
        narrador.compuertaHablar = Completer<void>();

        final primera = vm().reproducir('Texto');
        final segunda = vm().reproducir('Texto');
        narrador.compuertaHablar!.complete();
        await Future.wait([primera, segunda]);

        expect(narrador.textosHablados, hasLength(1));
      },
    );

    test('tras terminar de hablar se puede volver a escuchar', () async {
      iniciar();
      await vm().reproducir('Texto');
      narrador.emitir(EstadoNarracion.inactivo);
      await pumpEventQueue();

      await vm().reproducir('Texto');

      expect(narrador.textosHablados, hasLength(2));
    });

    test('el fin natural de la narración vuelve a inactivo', () async {
      iniciar();
      await vm().reproducir('Texto');

      narrador.emitir(EstadoNarracion.inactivo);
      await pumpEventQueue();

      expect(estado().fase, EstadoNarracion.inactivo);
    });

    test('RF-05-E05: al desecharse detiene la voz', () async {
      iniciar();
      await vm().reproducir('Texto');
      final detenciones = narrador.detenciones;

      suscripcion.close();
      await pumpEventQueue();

      expect(narrador.detenciones, greaterThan(detenciones));
    });

    test('tras desecharse ignora los eventos del motor', () async {
      iniciar();
      final recibidos = <EstadoControlNarracion>[];
      final observador = contenedor.listen(
        narracionViewModelProvider(id),
        (_, nuevo) => recibidos.add(nuevo),
      );
      suscripcion.close();
      observador.close();
      await pumpEventQueue();

      narrador.emitir(EstadoNarracion.narrando);
      await pumpEventQueue();

      expect(recibidos, isEmpty);
    });

    test('M1: un solo motor: dos ids comparten el stream y desechar uno detiene la voz', () async {
      iniciar();
      final otro = contenedor.listen(
        narracionViewModelProvider('otro_lugar'),
        (_, _) {},
      );
      await vm().reproducir('Texto');
      await pumpEventQueue();
      expect(otro.read().fase, EstadoNarracion.narrando);
      final antes = narrador.detenciones;

      otro.close();
      await pumpEventQueue();

      expect(narrador.detenciones, greaterThan(antes));
    });
  });
}
