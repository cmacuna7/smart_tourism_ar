// H4 (reactivación de fallidas por autorización, cuota sin gastar intentos) y
// H15 (los timeouts se cuentan aparte y no bloquean a las demás entradas).
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/sincronizacion/data/politica_reintentos.dart';
import 'package:smart_tourism_ar/features/sincronizacion/data/sincronizador_pendientes.dart';

import '../../../fakes/datos_prueba.dart';
import '../../../fakes/despachador_remoto_fake.dart';
import '../../../fakes/entorno_bd.dart';
import '../../../fakes/reloj_fijo.dart';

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
  });

  tearDown(() => entorno.cerrar());

  Future<void> marcar(String id) => entorno.favoritos.marcar(
    favoritoPrueba(atractivoId: id, fecha: reloj.ahoraUtc()),
  );

  Future<Map<String, Object?>> fila(String id) async => (await entorno.db.query(
    TablaCola.tabla,
    where: '${TablaCola.entidadId} = ?',
    whereArgs: [id],
  )).single;

  group('H4: permission-denied', () {
    test('la entrada fallida por autorización se reactiva una vez por '
        'arranque y, si vuelve a fallar, queda fallida', () async {
      await marcar('atractivo_a');
      despachador.respuesta = (_) => const Fallo(NoAutorizadoFailure());
      await sincronizador.sincronizar('u1');
      expect((await fila('atractivo_a'))[TablaCola.estado], 'fallida');

      // Mismo arranque: no se reactiva de nuevo.
      reloj.avanzar(const Duration(minutes: 1));
      await sincronizador.sincronizar('u1');
      expect(despachador.enviados, hasLength(1));
      expect((await fila('atractivo_a'))[TablaCola.estado], 'fallida');

      // Arranque nuevo (otro sincronizador): se reactiva y esta vez entra.
      despachador.respuesta = (_) => const Exito(null);
      final nuevo = SincronizadorPendientes(
        entorno.cola,
        despachador,
        PoliticaReintentos(),
        reloj,
      );
      expect(await nuevo.sincronizar('u1'), 1);
      expect(await entorno.filas(TablaCola.tabla), isEmpty);
    });

    test(
      'solo se reactivan las fallidas por autorización, no las demás',
      () async {
        await marcar('atractivo_a');
        await marcar('atractivo_b');
        despachador.respuesta = (e) => e.entidadId == 'atractivo_a'
            ? const Fallo(NoAutorizadoFailure())
            : const Fallo(DatosInvalidosFailure());
        await sincronizador.sincronizar('u1');
        despachador.enviados.clear();
        despachador.respuesta = (_) => const Exito(null);

        final nuevo = SincronizadorPendientes(
          entorno.cola,
          despachador,
          PoliticaReintentos(),
          reloj,
        );
        await nuevo.sincronizar('u1');

        expect(despachador.enviados, ['atractivo_a']);
        expect((await fila('atractivo_b'))[TablaCola.estado], 'fallida');
      },
    );
  });

  group('H4: resource-exhausted', () {
    test('no gasta intentos, detiene la pasada y espera mucho', () async {
      await marcar('atractivo_a');
      await marcar('atractivo_b');
      despachador.respuesta = (_) => const Fallo(LimiteDeUsoFailure());
      final antes = reloj.ahoraUtc();

      await sincronizador.sincronizar('u1');

      expect(despachador.enviados, hasLength(1));
      final f = await fila('atractivo_a');
      expect(f[TablaCola.intentos], 0);
      expect(f[TablaCola.estado], 'pendiente');
      final espera = DateTime.parse(f[TablaCola.proximoIntentoUtc]! as String)
          .difference(antes);
      expect(espera, greaterThanOrEqualTo(kEsperaMaxima));
    });
  });

  group('H15: timeouts con tope', () {
    test('hasta $kMaxTimeoutsSinGastar timeouts no gastan intentos y '
        'detienen la pasada', () async {
      await marcar('atractivo_a');
      await marcar('atractivo_b');
      despachador.respuesta = (_) => const Fallo(TiempoAgotadoFailure());

      for (var i = 0; i < kMaxTimeoutsSinGastar; i++) {
        reloj.avanzar(const Duration(minutes: 10));
        await sincronizador.sincronizar('u1');
      }

      expect((await fila('atractivo_a'))[TablaCola.intentos], 0);
      expect(despachador.enviados, everyElement('atractivo_a'));
    });

    test('pasado el tope la entrada cuenta como fallo normal y las '
        'siguientes se procesan', () async {
      await marcar('atractivo_a');
      await marcar('atractivo_b');
      despachador.respuesta = (e) => e.entidadId == 'atractivo_a'
          ? const Fallo(TiempoAgotadoFailure())
          : const Exito(null);
      for (var i = 0; i < kMaxTimeoutsSinGastar; i++) {
        reloj.avanzar(const Duration(minutes: 10));
        await sincronizador.sincronizar('u1');
      }
      expect(await entorno.filas(TablaCola.tabla), hasLength(2));

      reloj.avanzar(const Duration(minutes: 10));
      final enviadas = await sincronizador.sincronizar('u1');

      expect(enviadas, 1, reason: 'atractivo_b ya no queda bloqueado');
      final f = await fila('atractivo_a');
      expect(f[TablaCola.intentos], 1);
      expect(f[TablaCola.estado], 'pendiente');
    });
  });
}
