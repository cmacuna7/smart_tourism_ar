// Hallazgos N1 (entrada `en_proceso` tras un error de escritura de la cola),
// N2 (`iniciar` durante una pasada) y N3 (alta posterior a una baja pendiente).
import 'dart:async';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/data/bd/fechas_sqlite.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/features/sincronizacion/data/politica_reintentos.dart';
import 'package:smart_tourism_ar/features/sincronizacion/data/sincronizador_pendientes.dart';

import '../../../fakes/datos_prueba.dart';
import '../../../fakes/despachador_remoto_fake.dart';
import '../../../fakes/entorno_bd.dart';
import '../../../fakes/reloj_fijo.dart';

final class _SinJitter implements Random {
  @override
  bool nextBool() => false;

  @override
  double nextDouble() => 0;

  @override
  int nextInt(int max) => 0;
}

void main() {
  late EntornoBd entorno;
  late DespachadorRemotoFake despachador;
  late SincronizadorPendientes sincronizador;

  setUp(() async {
    entorno = await EntornoBd.crear(
      atractivos: [atractivoPrueba(id: 'atractivo_a')],
    );
    despachador = DespachadorRemotoFake();
    sincronizador = SincronizadorPendientes(
      entorno.cola,
      despachador,
      PoliticaReintentos(_SinJitter()),
      RelojFijo(DateTime.utc(2026, 11, 26, 13)),
    );
  });

  tearDown(() => entorno.cerrar());

  Future<Map<String, Object?>> fila() async =>
      (await entorno.filas(TablaCola.tabla)).single;

  group('N1: error al escribir la cola tras el envío', () {
    test(
      'la entrada queda en proceso y la siguiente pasada la recupera',
      () async {
        await entorno.favoritos.marcar(
          favoritoPrueba(atractivoId: 'atractivo_a'),
        );
        despachador.alEnviar = (_) => entorno.db.execute(
          'CREATE TRIGGER falla_borrado BEFORE DELETE ON ${TablaCola.tabla} '
          "BEGIN SELECT RAISE(ABORT, 'disco lleno'); END",
        );

        await expectLater(sincronizador.sincronizar('u1'), throwsException);
        expect((await fila())[TablaCola.estado], 'en_proceso');

        await entorno.db.execute('DROP TRIGGER falla_borrado');
        despachador.alEnviar = null;
        final enviadas = await sincronizador.sincronizar('u1');

        expect(enviadas, 1);
        expect(await entorno.filas(TablaCola.tabla), isEmpty);
        expect(despachador.enviados, ['atractivo_a', 'atractivo_a']);
      },
    );
  });

  group('N2: iniciar durante una pasada', () {
    test('no devuelve a pendiente la entrada reclamada', () async {
      await entorno.favoritos.marcar(
        favoritoPrueba(atractivoId: 'atractivo_a'),
      );
      final liberar = Completer<void>();
      despachador.alEnviar = (_) => liberar.future;

      final pasada = sincronizador.sincronizar('u1');
      while (despachador.enviados.isEmpty) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }

      await sincronizador.iniciar();
      expect((await fila())[TablaCola.estado], 'en_proceso');

      liberar.complete();
      expect(await pasada, 1);
      expect(despachador.enviados, ['atractivo_a'], reason: 'un solo envío');
    });

    test('sin pasada en curso recupera lo que quedó en proceso', () async {
      await entorno.favoritos.marcar(
        favoritoPrueba(atractivoId: 'atractivo_a'),
      );
      await entorno.cola.reclamarSiguiente('u1', DateTime.utc(2027));
      expect((await fila())[TablaCola.estado], 'en_proceso');

      await sincronizador.iniciar();

      expect((await fila())[TablaCola.estado], 'pendiente');
    });
  });

  group('N3: marcar después de desmarcar', () {
    final marca = DateTime.utc(2026, 11, 26, 12);

    test(
      'con el reloj atrasado el alta queda 1 ms después de la baja',
      () async {
        await entorno.favoritos.marcar(
          favoritoPrueba(atractivoId: 'atractivo_a', fecha: marca),
        );
        final baja = marca.add(const Duration(minutes: 10));
        await entorno.favoritos.desmarcar(
          usuarioId: 'u1',
          atractivoId: 'atractivo_a',
          fechaUtc: baja,
        );

        await entorno.favoritos.marcar(
          favoritoPrueba(
            atractivoId: 'atractivo_a',
            fecha: marca.add(const Duration(minutes: 5)),
          ),
        );

        final esperada = fechaASql(baja.add(const Duration(milliseconds: 1)));
        final favoritos = await entorno.filas(TablaFavorito.tabla);
        expect(favoritos.single[TablaFavorito.fechaUtc], esperada);
        expect((await fila())[TablaCola.payload], contains(esperada));
      },
    );

    test('sin baja pendiente la fecha no cambia', () async {
      await entorno.favoritos.marcar(
        favoritoPrueba(atractivoId: 'atractivo_a', fecha: marca),
      );

      final favoritos = await entorno.filas(TablaFavorito.tabla);
      expect(favoritos.single[TablaFavorito.fechaUtc], fechaASql(marca));
    });

    test('con una fecha posterior a la baja se conserva', () async {
      await entorno.favoritos.marcar(
        favoritoPrueba(atractivoId: 'atractivo_a', fecha: marca),
      );
      await entorno.favoritos.desmarcar(
        usuarioId: 'u1',
        atractivoId: 'atractivo_a',
        fechaUtc: marca.add(const Duration(minutes: 1)),
      );
      final despues = marca.add(const Duration(hours: 1));

      await entorno.favoritos.marcar(
        favoritoPrueba(atractivoId: 'atractivo_a', fecha: despues),
      );

      final favoritos = await entorno.filas(TablaFavorito.tabla);
      expect(favoritos.single[TablaFavorito.fechaUtc], fechaASql(despues));
    });
  });
}
