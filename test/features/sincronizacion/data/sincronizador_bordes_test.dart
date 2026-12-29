// TC-108 / TC-079 (RNF-08): bordes del sincronizador y de la política de
// reintentos: 8 intentos exactos, backoff acumulado, un solo proceso, recuperación
// tras cierre inesperado y aislamiento por usuario.
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/sincronizacion/data/politica_reintentos.dart';
import 'package:smart_tourism_ar/features/sincronizacion/data/sincronizador_pendientes.dart';

import '../../../fakes/bd_prueba.dart';
import '../../../fakes/datos_prueba.dart';
import '../../../fakes/despachador_remoto_fake.dart';
import '../../../fakes/entorno_bd.dart';
import '../../../fakes/reloj_fijo.dart';

class _SinJitter implements Random {
  @override
  double nextDouble() => 0;
  @override
  bool nextBool() => false;
  @override
  int nextInt(int max) => 0;
}

void main() {
  group('PoliticaReintentos (bordes)', () {
    final politica = PoliticaReintentos(_SinJitter());

    test('la espera crece 2, 4, 8, ... y se estabiliza en 300 s', () {
      final esperas = [
        for (var i = 0; i <= 9; i++) politica.espera(i).inSeconds,
      ];
      expect(esperas, [2, 4, 8, 16, 32, 64, 128, 256, 300, 300]);
    });

    test('es monótona no decreciente para cualquier cantidad de intentos', () {
      var anterior = Duration.zero;
      for (var i = 0; i < 100; i++) {
        final espera = politica.espera(i);
        expect(espera, greaterThanOrEqualTo(anterior));
        expect(espera, lessThanOrEqualTo(kEsperaMaxima));
        anterior = espera;
      }
    });

    test('el exponente muy grande no desborda ni lanza', () {
      expect(politica.espera(1 << 20), kEsperaMaxima);
      expect(politica.espera(64), kEsperaMaxima);
    });

    test('con jitter máximo la espera nunca supera 360 s (300 + 20 %)', () {
      for (var i = 0; i < 40; i++) {
        final espera = PoliticaReintentos(Random(i)).espera(30);
        expect(espera, lessThanOrEqualTo(const Duration(seconds: 360)));
        expect(espera, greaterThanOrEqualTo(kEsperaMaxima));
      }
    });

    test('agotado: 0 a 7 intentos no, 8 o más sí (incluye negativos)', () {
      for (var i = -1; i < 8; i++) {
        expect(politica.agotado(i), isFalse, reason: 'intentos=$i');
      }
      for (final i in [8, 9, 1000]) {
        expect(politica.agotado(i), isTrue, reason: 'intentos=$i');
      }
      expect(kMaxIntentos, 8);
    });

    test('clasifica cada Failure como recuperable o de falta de red', () {
      final noRecuperables = <Failure>[
        const NoAutorizadoFailure(),
        const ValidacionFailure({}),
        const DatosInvalidosFailure(),
      ];
      final recuperables = <Failure>[
        const SinConexionFailure(),
        const TiempoAgotadoFailure(),
        const ServicioNoDisponibleFailure(),
        const LimiteDeUsoFailure(),
        const ConflictoFailure(),
        const NoEncontradoFailure(),
        const DesconocidoFailure(),
        const AlmacenamientoFailure(),
      ];
      for (final f in noRecuperables) {
        expect(politica.esRecuperable(f), isFalse, reason: '${f.runtimeType}');
      }
      for (final f in recuperables) {
        expect(politica.esRecuperable(f), isTrue, reason: '${f.runtimeType}');
      }
      expect(
        [...noRecuperables, ...recuperables].where(politica.esFaltaDeRed),
        // H4: SinConexion, TiempoAgotado y LimiteDeUso (cuota) no gastan
        // intentos.
        hasLength(3),
      );
    });
  });

  group('SincronizadorPendientes (bordes)', () {
    late EntornoBd entorno;
    late RelojFijo reloj;
    late DespachadorRemotoFake despachador;
    late SincronizadorPendientes sincronizador;

    SincronizadorPendientes crear() => SincronizadorPendientes(
      entorno.cola,
      despachador,
      PoliticaReintentos(_SinJitter()),
      reloj,
    );

    setUp(() async {
      entorno = await EntornoBd.crear(
        atractivos: [
          for (var i = 0; i < 12; i++) atractivoPrueba(id: 'atractivo_$i'),
        ],
      );
      await sembrarUsuario(entorno.db, id: 'u2');
      reloj = RelojFijo();
      despachador = DespachadorRemotoFake();
      sincronizador = crear();
    });

    tearDown(() => entorno.cerrar());

    Future<void> favoritos(
      Iterable<int> indices, {
      String usuario = 'u1',
    }) async {
      for (final i in indices) {
        await entorno.favoritos.marcar(
          favoritoPrueba(usuarioId: usuario, atractivoId: 'atractivo_$i'),
        );
      }
    }

    Future<Map<String, Object?>> fila(int i, {String usuario = 'u1'}) async =>
        (await entorno.db.query(
          TablaCola.tabla,
          where: '${TablaCola.entidadId} = ? AND ${TablaCola.usuarioId} = ?',
          whereArgs: ['atractivo_$i', usuario],
        )).single;

    Future<void> fijarIntentos(int i, int intentos) => entorno.db.update(
      TablaCola.tabla,
      {TablaCola.intentos: intentos},
      where: '${TablaCola.entidadId} = ?',
      whereArgs: ['atractivo_$i'],
    );

    test('cola vacía: no envía nada y devuelve 0', () async {
      expect(await sincronizador.sincronizar('u1'), 0);
      expect(despachador.enviados, isEmpty);
    });

    test('el intento 7 reprograma y el 8 pasa a fallida (RF-08-E10)', () async {
      await favoritos([0, 1]);
      await fijarIntentos(0, 6); // fallar lo lleva a 7: aún reintenta
      await fijarIntentos(1, 7); // fallar lo lleva a 8: agotado
      despachador.respuesta = (_) => const Fallo(ServicioNoDisponibleFailure());

      await sincronizador.sincronizar('u1');

      final sieteIntentos = await fila(0);
      expect(sieteIntentos[TablaCola.estado], 'pendiente');
      expect(sieteIntentos[TablaCola.intentos], 7);
      final ochoIntentos = await fila(1);
      expect(ochoIntentos[TablaCola.estado], 'fallida');
      expect(ochoIntentos[TablaCola.intentos], 8);
      expect(ochoIntentos[TablaCola.ultimoError], 'Servicio no disponible');
    });

    test('el backoff se acumula en cada fallo: 2 s, 4 s, 8 s', () async {
      await favoritos([0]);
      despachador.respuesta = (_) => const Fallo(ServicioNoDisponibleFailure());
      final esperas = <int>[];

      for (var i = 0; i < 3; i++) {
        final antes = reloj.ahoraUtc();
        await sincronizador.sincronizar('u1');
        final proximo = DateTime.parse(
          (await fila(0))[TablaCola.proximoIntentoUtc]! as String,
        );
        esperas.add(proximo.difference(antes).inSeconds);
        reloj.avanzar(Duration(seconds: esperas.last));
      }

      expect(esperas, [2, 4, 8]);
    });

    test('un fallo no recuperable no consume la espera: queda fallida a la primera', () async {
      await favoritos([0]);
      despachador.respuesta = (_) => const Fallo(ValidacionFailure({'x': 'y'}));

      await sincronizador.sincronizar('u1');

      final f = await fila(0);
      expect(f[TablaCola.estado], 'fallida');
      expect(f[TablaCola.intentos], 1);
      expect(f[TablaCola.ultimoError], 'Datos inválidos');
    });

    test(
      'TiempoAgotado también detiene el proceso sin gastar intentos',
      () async {
        await favoritos([0, 1]);
        despachador.respuesta = (_) => const Fallo(TiempoAgotadoFailure());

        await sincronizador.sincronizar('u1');

        expect(despachador.enviados, hasLength(1));
        expect((await fila(0))[TablaCola.intentos], 0);
        expect(
          (await fila(0))[TablaCola.ultimoError],
          'La operación tardó demasiado',
        );
      },
    );

    test('solo procesa la cola del usuario indicado', () async {
      await favoritos([0, 1]);
      await favoritos([2], usuario: 'u2');

      expect(await sincronizador.sincronizar('u1'), 2);

      expect(despachador.enviados, ['atractivo_0', 'atractivo_1']);
      expect((await fila(2, usuario: 'u2'))[TablaCola.estado], 'pendiente');
    });

    test(
      'lo encolado mientras se envía se procesa en la misma ejecución',
      () async {
        await favoritos([0]);
        var inyectado = false;
        despachador.alEnviar = (_) async {
          if (inyectado) return;
          inyectado = true;
          await favoritos([1]);
          // Una llamada concurrente solo marca "volver a ejecutar".
          expect(await sincronizador.sincronizar('u1'), 0);
        };

        final enviadas = await sincronizador.sincronizar('u1');

        expect(enviadas, 2);
        expect(despachador.enviados, ['atractivo_0', 'atractivo_1']);
        expect(await entorno.filas(TablaCola.tabla), isEmpty);
      },
    );

    test(
      'dos sincronizadores sobre la misma cola nunca envían dos veces lo mismo',
      () async {
        await favoritos(List.generate(12, (i) => i));
        final otro = crear();
        despachador.alEnviar = (_) => Future<void>.delayed(Duration.zero);

        final enviadas = await Future.wait([
          sincronizador.sincronizar('u1'),
          otro.sincronizar('u1'),
        ]);

        expect(enviadas.reduce((a, b) => a + b), 12);
        expect(despachador.enviados.toSet(), hasLength(12));
        expect(despachador.enviados, hasLength(12), reason: 'sin duplicados');
        expect(await entorno.filas(TablaCola.tabla), isEmpty);
      },
    );

    test(
      'tras un cierre inesperado, iniciar() recupera y nada se pierde (RNF-08)',
      () async {
        await favoritos([0, 1, 2]);
        await entorno.cola.reclamarSiguiente('u1', reloj.ahoraUtc());
        await entorno.cola.reclamarSiguiente('u1', reloj.ahoraUtc());
        // "Crash": las dos reclamadas quedan en_proceso y no se envió nada.
        // Decisión de diseño (hallazgo 9): la primera pasada ya recupera lo
        // en_proceso, sin depender de que alguien llame a iniciar().
        expect(await sincronizador.sincronizar('u1'), 3);

        await sincronizador.iniciar();
        expect(await sincronizador.sincronizar('u1'), 0);

        expect(await entorno.filas(TablaCola.tabla), isEmpty);
        expect(despachador.enviados.toSet(), hasLength(3));
      },
    );

    test('el estado de ejecución se libera aunque no haya trabajo', () async {
      await sincronizador.sincronizar('u1');
      await favoritos([0]);

      expect(await sincronizador.sincronizar('u1'), 1);
    });

    test(
      'un favorito desmarcado antes de enviarse viaja como eliminar',
      () async {
        await favoritos([0]);
        await entorno.favoritos.desmarcar(
          usuarioId: 'u1',
          atractivoId: 'atractivo_0',
          fechaUtc: reloj.ahoraUtc(),
        );
        String? operacion;
        despachador.respuesta = (e) {
          operacion = e.operacion.name;
          return const Exito(null);
        };

        await sincronizador.sincronizar('u1');

        expect(operacion, 'eliminar');
        expect(despachador.enviados, ['atractivo_0']);
      },
    );
  });
}
