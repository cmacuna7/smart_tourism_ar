// Robustez del sincronizador (hallazgos de revisión de la fase 1): excepciones
// del despachador, concurrencia entre usuarios, cierre de sesión con envío en
// vuelo, recuperación perezosa y cola cerrada.
import 'dart:async';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/core/domain/puertos/reloj.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/auth/domain/usecases/cerrar_sesion.dart';
import 'package:smart_tourism_ar/features/auth/domain/value_objects/resultado_cierre_sesion.dart';
import 'package:smart_tourism_ar/features/sincronizacion/data/politica_reintentos.dart';
import 'package:smart_tourism_ar/features/sincronizacion/data/repositories/sincronizacion_repository_impl.dart';
import 'package:smart_tourism_ar/features/sincronizacion/data/sincronizador_pendientes.dart';
import 'package:smart_tourism_ar/features/sincronizacion/domain/value_objects/resumen_sincronizacion.dart';

import '../../../fakes/bd_prueba.dart';
import '../../../fakes/datos_prueba.dart';
import '../../../fakes/despachador_remoto_fake.dart';
import '../../../fakes/entorno_bd.dart';
import '../../../fakes/mocks.dart';
import '../../../fakes/monitor_conectividad_fake.dart';
import '../../../fakes/reloj_fijo.dart';

final class _RelojQueLanza implements Reloj {
  @override
  DateTime ahoraUtc() => throw StateError('reloj roto');
}

void main() {
  late EntornoBd entorno;
  late RelojFijo reloj;
  late DespachadorRemotoFake despachador;
  late SincronizadorPendientes sincronizador;

  setUp(() async {
    entorno = await EntornoBd.crear(
      atractivos: [
        atractivoPrueba(id: 'atractivo_a'),
        atractivoPrueba(id: 'atractivo_b'),
        atractivoPrueba(id: 'atractivo_c'),
      ],
    );
    await sembrarUsuario(entorno.db, id: 'u2');
    reloj = RelojFijo();
    despachador = DespachadorRemotoFake();
    sincronizador = SincronizadorPendientes(
      entorno.cola,
      despachador,
      PoliticaReintentos(_SinJitter()),
      reloj,
    );
  });

  tearDown(() => entorno.cerrar());

  Future<void> encolar(List<String> ids, {String usuarioId = 'u1'}) async {
    for (final id in ids) {
      await entorno.favoritos.marcar(
        favoritoPrueba(usuarioId: usuarioId, atractivoId: id),
      );
    }
  }

  Future<Map<String, Object?>> fila(String entidadId) async =>
      (await entorno.db.query(
        TablaCola.tabla,
        where: '${TablaCola.entidadId} = ?',
        whereArgs: [entidadId],
      )).single;

  /// Retiene el primer envío hasta que se complete el `Completer` devuelto.
  Completer<void> retenerPrimerEnvio() {
    final liberar = Completer<void>();
    var primero = true;
    despachador.alEnviar = (_) async {
      if (!primero) return;
      primero = false;
      await liberar.future;
    };
    return liberar;
  }

  Future<void> esperarPrimerEnvio() async {
    while (despachador.enviados.isEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  group('excepciones del despachador', () {
    test('un StateError es un fallo recuperable que cuenta intento', () async {
      await encolar(['atractivo_a']);
      despachador.respuesta = (_) => throw StateError('boom');

      expect(await sincronizador.sincronizar('u1'), 0);

      final f = await fila('atractivo_a');
      expect(f[TablaCola.estado], 'pendiente');
      expect(f[TablaCola.intentos], 1);
      expect(f[TablaCola.ultimoError], const DesconocidoFailure().mensaje);
    });

    test('tras 8 pasadas con excepción queda fallida', () async {
      await encolar(['atractivo_a']);
      despachador.respuesta = (_) => throw StateError('boom');

      for (var i = 0; i < 8; i++) {
        await sincronizador.sincronizar('u1');
        reloj.avanzar(const Duration(minutes: 10));
      }

      final f = await fila('atractivo_a');
      expect(f[TablaCola.estado], 'fallida');
      expect(f[TablaCola.intentos], 8);
    });

    test('las demás entradas de la pasada se siguen enviando', () async {
      await encolar(['atractivo_a', 'atractivo_b']);
      despachador.respuesta = (e) => e.entidadId == 'atractivo_a'
          ? throw StateError('boom')
          : const Exito(null);

      expect(await sincronizador.sincronizar('u1'), 1);

      expect(despachador.enviados, ['atractivo_a', 'atractivo_b']);
      expect((await fila('atractivo_a'))[TablaCola.intentos], 1);
      expect(await entorno.filas(TablaCola.tabla), hasLength(1));
    });

    test(
      'el repositorio traduce una excepción no controlada a Fallo',
      () async {
        await encolar(['atractivo_a']);
        final repo = SincronizacionRepositoryImpl(
          entorno.cola,
          SincronizadorPendientes(
            entorno.cola,
            despachador,
            PoliticaReintentos(),
            _RelojQueLanza(),
          ),
          reloj,
        );

        final resultado = await repo.sincronizarPendientes('u1');

        expect(
          (resultado as Fallo<ResumenSincronizacion>).failure,
          isA<DesconocidoFailure>(),
        );
      },
    );
  });

  test('el backoff cuenta desde el momento del fallo, no del inicio de la '
      'pasada', () async {
    await encolar(['atractivo_a']);
    despachador.alEnviar = (_) async {
      reloj.avanzar(const Duration(seconds: 5));
    };
    despachador.respuesta = (_) => const Fallo(ServicioNoDisponibleFailure());

    await sincronizador.sincronizar('u1');

    expect(
      (await fila('atractivo_a'))[TablaCola.proximoIntentoUtc],
      '2026-11-26T12:00:07.000Z',
    );
  });

  group('concurrencia', () {
    test('una llamada durante la ejecución usa el último usuario', () async {
      await encolar(['atractivo_a']);
      await encolar(['atractivo_b'], usuarioId: 'u2');
      final liberar = retenerPrimerEnvio();

      final primera = sincronizador.sincronizar('u1');
      await esperarPrimerEnvio();
      expect(await sincronizador.sincronizar('u2'), 0);
      liberar.complete();
      await primera;

      expect(await entorno.cola.contar('u2'), (pendientes: 0, fallidas: 0));
      expect(despachador.enviados, ['atractivo_a', 'atractivo_b']);
    });

    test('esperarFin completa al terminar la ejecución en curso', () async {
      await encolar(['atractivo_a']);
      final liberar = retenerPrimerEnvio();

      final ejecucion = sincronizador.sincronizar('u1');
      await esperarPrimerEnvio();
      var terminado = false;
      final fin = sincronizador.esperarFin().then((_) => terminado = true);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(terminado, isFalse);

      liberar.complete();
      await Future.wait([ejecucion, fin]);

      expect(terminado, isTrue);
    });

    test('esperarFin sin ejecución completa de inmediato', () async {
      await sincronizador.esperarFin();
    });

    test(
      'CerrarSesion espera el envío en vuelo y cierra sin descartar',
      () async {
        await encolar(['atractivo_a']);
        final liberar = retenerPrimerEnvio();
        final auth = AuthRepositoryMock();
        when(() => auth.usuarioActual).thenReturn(usuarioPrueba());
        when(auth.cerrarSesion).thenAnswer((_) async => const Exito(null));
        final cierre = CerrarSesion(
          auth,
          SincronizacionRepositoryImpl(entorno.cola, sincronizador, reloj),
          MonitorConectividadFake(),
          const Duration(seconds: 5),
        );

        final enVuelo = sincronizador.sincronizar('u1');
        await esperarPrimerEnvio();
        final resultado = cierre();
        await Future<void>.delayed(const Duration(milliseconds: 30));
        liberar.complete();

        expect(
          ((await resultado) as Exito<ResultadoCierreSesion>).valor,
          isA<SesionCerrada>(),
        );
        await enVuelo;
        verify(auth.cerrarSesion).called(1);
      },
    );
  });

  group('recuperación perezosa de en_proceso', () {
    test('un solo sincronizar envía también lo que quedó reclamado', () async {
      await encolar(['atractivo_a', 'atractivo_b', 'atractivo_c']);
      await entorno.cola.reclamarSiguiente('u1', reloj.ahoraUtc());
      await entorno.cola.reclamarSiguiente('u1', reloj.ahoraUtc());

      expect(await sincronizador.sincronizar('u1'), 3);

      expect(await entorno.filas(TablaCola.tabla), isEmpty);
    });
  });

  group('cola cerrada', () {
    test(
      'marcar un favorito tras cerrar la cola no lanza y persiste',
      () async {
        await entorno.cola.cerrar();

        await entorno.favoritos.marcar(
          favoritoPrueba(atractivoId: 'atractivo_a'),
        );

        expect(await entorno.filas(TablaFavorito.tabla), hasLength(1));
        expect(await entorno.filas(TablaCola.tabla), hasLength(1));
      },
    );

    test('observarTotal con la base cerrada emite error, sin errores '
        'asíncronos sin capturar', () async {
      final errores = <Object>[];
      final suscripcion = entorno.cola
          .observarTotal('u1')
          .listen((_) {}, onError: errores.add);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await entorno.db.close();

      entorno.cola.avisarCambio();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await suscripcion.cancel();

      expect(errores, isNotEmpty);
    });
  });
}

class _SinJitter implements Random {
  @override
  double nextDouble() => 0;
  @override
  bool nextBool() => false;
  @override
  int nextInt(int max) => 0;
}
