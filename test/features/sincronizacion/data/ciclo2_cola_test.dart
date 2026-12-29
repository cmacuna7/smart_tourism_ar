// Ciclo 2: avisos de la cola (B-2, B-3), recuperación acotada (B-5), reactivación
// por antigüedad y tras timeouts (N-2, I-6), adelanto de reintentos de red (N-2)
// y clasificación código -> recuperable (B-6).
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/core/data/cola/cola_sincronizacion_local_datasource.dart';
import 'package:smart_tourism_ar/core/data/firebase/mapeo_errores_firebase.dart';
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

  SincronizadorPendientes nuevo() => SincronizadorPendientes(
    entorno.cola,
    despachador,
    PoliticaReintentos(),
    reloj,
  );

  setUp(() async {
    entorno = await EntornoBd.crear(
      atractivos: [
        atractivoPrueba(id: 'atractivo_a'),
        atractivoPrueba(id: 'atractivo_b'),
      ],
    );
    reloj = RelojFijo();
    despachador = DespachadorRemotoFake();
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

  Future<int> avisosDeEscritura(Future<void> Function() accion) async {
    var avisos = 0;
    final suscripcion = entorno.cola.escrituras.listen((_) => avisos++);
    await accion();
    await Future<void>.delayed(Duration.zero);
    await suscripcion.cancel();
    return avisos;
  }

  group('avisos (B-2, B-3)', () {
    test('B-2: reintentarFallidas avisa como escritura', () async {
      await marcar('atractivo_a');
      final e = await entorno.cola.reclamarSiguiente('u1', reloj.ahoraUtc());
      await entorno.cola.marcarFallida(e!.id!, intentos: 8, error: 'x');

      final avisos = await avisosDeEscritura(
        () => entorno.cola.reintentarFallidas('u1', reloj.ahoraUtc()),
      );

      expect(avisos, 1);
      expect((await fila('atractivo_a'))[TablaCola.estado], 'pendiente');
    });

    test('B-3: alinearDesdeServidor restituye sin avisar escritura', () async {
      final t1 = reloj.ahoraUtc();
      await entorno.favoritos.marcar(
        favoritoPrueba(atractivoId: 'atractivo_a', fecha: t1),
      );
      await entorno.favoritos.desmarcar(
        usuarioId: 'u1',
        atractivoId: 'atractivo_a',
        fechaUtc: t1.add(const Duration(minutes: 1)),
      );
      final baja = await entorno.cola.reclamarSiguiente(
        'u1',
        t1.add(const Duration(minutes: 5)),
      );

      final totales = <int>[];
      final suscripcionTotal = entorno.cola
          .observarTotal('u1')
          .listen(totales.add);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final antes = totales.length;
      final avisos = await avisosDeEscritura(
        () => entorno.favoritos.alinearDesdeServidor(
          favoritoPrueba(
            atractivoId: 'atractivo_a',
            fecha: t1.add(const Duration(hours: 1)),
          ),
          baja!.id!,
        ),
      );

      await Future<void>.delayed(const Duration(milliseconds: 50));
      await suscripcionTotal.cancel();
      expect(avisos, 0, reason: 'sin bucle con el sincronizador');
      expect(
        totales.length,
        greaterThan(antes),
        reason: 'observarTotal se entera de la restitución (avisarCambio)',
      );
      expect(await entorno.filas(TablaFavorito.tabla), hasLength(1));
    });
  });

  group('B-5: recuperación acotada al arrancar', () {
    test('un vencimiento lejano (reloj adelantado y luego atrasado) se '
        'envía en el siguiente arranque', () async {
      await marcar('atractivo_a');
      final base = reloj.ahoraUtc();
      reloj.avanzar(const Duration(days: 30));
      despachador.respuesta = (_) => const Fallo(SinConexionFailure());
      await nuevo().sincronizar('u1');
      expect(
        DateTime.parse(
          (await fila('atractivo_a'))[TablaCola.proximoIntentoUtc]! as String,
        ).isAfter(base.add(const Duration(days: 29))),
        isTrue,
      );

      reloj.fijar(base);
      despachador.respuesta = (_) => const Exito(null);
      final enviadas = await nuevo().sincronizar('u1');

      expect(enviadas, 1);
    });
  });

  group('N-2 e I-6: reactivación tras timeouts y por antigüedad', () {
    test('16 timeouts dejan la entrada fallida y un arranque nuevo la '
        'envía', () async {
      await marcar('atractivo_a');
      despachador.respuesta = (_) => const Fallo(TiempoAgotadoFailure());
      final primero = nuevo();
      for (var i = 0; i < 2 * kMaxTimeoutsSinGastar; i++) {
        reloj.avanzar(const Duration(hours: 1));
        await primero.sincronizar('u1');
      }
      expect((await fila('atractivo_a'))[TablaCola.estado], 'fallida');

      despachador.respuesta = (_) => const Exito(null);
      final enviadas = await nuevo().sincronizar('u1');

      expect(enviadas, 1);
      expect(await entorno.filas(TablaCola.tabla), isEmpty);
    });

    test('una fallida de más de 7 días no se reactiva', () async {
      await marcar('atractivo_a');
      final e = await entorno.cola.reclamarSiguiente('u1', reloj.ahoraUtc());
      await entorno.cola.marcarFallida(
        e!.id!,
        intentos: 1,
        error: const NoAutorizadoFailure().mensaje,
      );
      reloj.avanzar(kAntiguedadReactivacion + const Duration(minutes: 1));

      await entorno.cola.reactivarFallidasRecuperables('u1', reloj.ahoraUtc());

      expect((await fila('atractivo_a'))[TablaCola.estado], 'fallida');
    });
  });

  group('N-2: adelantarReintentosDeRed', () {
    Future<int> encolarPendienteConError(String id, Failure error) async {
      await marcar(id);
      final e = await entorno.cola.reclamarSiguiente('u1', reloj.ahoraUtc());
      await entorno.cola.reprogramar(
        e!.id!,
        intentos: 1,
        proximoIntentoUtc: reloj.ahoraUtc().add(const Duration(minutes: 30)),
        error: error.mensaje,
      );
      return e.id!;
    }

    test('adelanta las de red y timeout, no las de cuota', () async {
      await encolarPendienteConError('atractivo_a', const SinConexionFailure());
      await encolarPendienteConError('atractivo_b', const LimiteDeUsoFailure());

      await entorno.cola.adelantarReintentosDeRed('u1', reloj.ahoraUtc());

      final a = await fila('atractivo_a');
      final b = await fila('atractivo_b');
      expect(
        DateTime.parse(a[TablaCola.proximoIntentoUtc]! as String),
        reloj.ahoraUtc(),
      );
      expect(
        DateTime.parse(b[TablaCola.proximoIntentoUtc]! as String),
        isNot(reloj.ahoraUtc()),
      );
      expect(await entorno.cola.proximoVencimiento('u1'), reloj.ahoraUtc());
    });
  });

  group('B-6: código de Firebase -> recuperable', () {
    const esperado = {
      'permission-denied': false,
      'invalid-argument': false,
      'out-of-range': false,
      'unauthenticated': true,
      'failed-precondition': true,
      'not-found': true,
      'already-exists': true,
      'unavailable': true,
      'deadline-exceeded': true,
      'resource-exhausted': true,
      'aborted': true,
      'internal': true,
    };
    final politica = PoliticaReintentos();
    for (final MapEntry(key: codigo, value: recuperable) in esperado.entries) {
      test('$codigo -> recuperable=$recuperable', () {
        final failure = mapearErrorFirebase(
          FirebaseException(plugin: 'cloud_firestore', code: codigo),
        );

        expect(politica.esRecuperable(failure), recuperable);
      });
    }
  });
}
