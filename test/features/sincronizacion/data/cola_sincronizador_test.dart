import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/core/data/cola/entrada_cola_model.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/tipo_entidad_sync.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/sincronizacion/data/datasources/remote/despachador_remoto.dart';
import 'package:smart_tourism_ar/features/sincronizacion/data/politica_reintentos.dart';
import 'package:smart_tourism_ar/features/sincronizacion/data/repositories/sincronizacion_repository_impl.dart';
import 'package:smart_tourism_ar/features/sincronizacion/data/sincronizador_pendientes.dart';
import 'package:smart_tourism_ar/features/sincronizacion/domain/value_objects/resumen_sincronizacion.dart';

import '../../../fakes/datos_prueba.dart';
import '../../../fakes/entorno_bd.dart';
import '../../../fakes/reloj_fijo.dart';

class _DespachadorFake implements DespachadorRemoto {
  final List<String> enviados = [];
  Resultado<void> Function(EntradaColaModel) respuesta = (_) =>
      const Exito(null);

  @override
  Future<Resultado<void>> enviar(EntradaColaModel entrada) async {
    enviados.add(entrada.entidadId);
    return respuesta(entrada);
  }
}

class _AleatorioFijo implements Random {
  _AleatorioFijo(this.valor);
  final double valor;

  @override
  double nextDouble() => valor;
  @override
  bool nextBool() => false;
  @override
  int nextInt(int max) => 0;
}

void main() {
  group('PoliticaReintentos', () {
    test('backoff exponencial 2 s x 2^n con tope de 300 s', () {
      final politica = PoliticaReintentos(_AleatorioFijo(0));
      expect(politica.espera(0), const Duration(seconds: 2));
      expect(politica.espera(1), const Duration(seconds: 4));
      expect(politica.espera(4), const Duration(seconds: 32));
      expect(politica.espera(7), const Duration(seconds: 256));
      expect(politica.espera(8), kEsperaMaxima);
      expect(politica.espera(1000), kEsperaMaxima);
    });

    test('el jitter suma hasta 20 % de la espera', () {
      expect(
        PoliticaReintentos(_AleatorioFijo(1)).espera(0),
        const Duration(milliseconds: 2400),
      );
      expect(
        PoliticaReintentos(_AleatorioFijo(0.5)).espera(10),
        const Duration(seconds: 330),
      );
      for (var i = 0; i < 50; i++) {
        final espera = PoliticaReintentos(Random(i)).espera(2);
        expect(espera, greaterThanOrEqualTo(const Duration(seconds: 8)));
        expect(espera, lessThanOrEqualTo(const Duration(milliseconds: 9600)));
      }
      expect(PoliticaReintentos().espera(0), greaterThanOrEqualTo(kEsperaBase));
    });

    test('agota a los 8 intentos y clasifica los fallos', () {
      final politica = PoliticaReintentos();
      expect(politica.agotado(7), isFalse);
      expect(politica.agotado(8), isTrue);
      expect(politica.esRecuperable(const NoAutorizadoFailure()), isFalse);
      expect(politica.esRecuperable(const ValidacionFailure({})), isFalse);
      expect(politica.esRecuperable(const DatosInvalidosFailure()), isFalse);
      expect(
        politica.esRecuperable(const ServicioNoDisponibleFailure()),
        isTrue,
      );
      expect(politica.esFaltaDeRed(const SinConexionFailure()), isTrue);
      expect(politica.esFaltaDeRed(const TiempoAgotadoFailure()), isTrue);
      expect(politica.esFaltaDeRed(const ConflictoFailure()), isFalse);
    });
  });

  group('cola y sincronizador', () {
    late EntornoBd entorno;
    late RelojFijo reloj;
    late _DespachadorFake despachador;
    late SincronizadorPendientes sincronizador;

    setUp(() async {
      entorno = await EntornoBd.crear(
        atractivos: [
          atractivoPrueba(id: 'atractivo_a'),
          atractivoPrueba(id: 'atractivo_b'),
          atractivoPrueba(id: 'atractivo_c'),
        ],
      );
      reloj = RelojFijo();
      despachador = _DespachadorFake();
      sincronizador = SincronizadorPendientes(
        entorno.cola,
        despachador,
        PoliticaReintentos(_AleatorioFijo(0)),
        reloj,
      );
    });

    tearDown(() => entorno.cerrar());

    Future<void> encolarFavoritos(List<String> ids) async {
      for (final id in ids) {
        await entorno.favoritos.marcar(favoritoPrueba(atractivoId: id));
      }
    }

    Future<Map<String, Object?>> fila(String entidadId) async =>
        (await entorno.db.query(
          TablaCola.tabla,
          where: '${TablaCola.entidadId} = ?',
          whereArgs: [entidadId],
        )).single;

    test('envía en orden de creación y vacía la cola', () async {
      await encolarFavoritos(['atractivo_a', 'atractivo_b', 'atractivo_c']);

      final enviadas = await sincronizador.sincronizar('u1');

      expect(enviadas, 3);
      expect(despachador.enviados, [
        'atractivo_a',
        'atractivo_b',
        'atractivo_c',
      ]);
      expect(await entorno.filas(TablaCola.tabla), isEmpty);
    });

    test(
      'un fallo recuperable reprograma con backoff y cuenta el intento',
      () async {
        await encolarFavoritos(['atractivo_a']);
        despachador.respuesta = (_) =>
            const Fallo(ServicioNoDisponibleFailure());

        expect(await sincronizador.sincronizar('u1'), 0);

        final f = await fila('atractivo_a');
        expect(f[TablaCola.estado], 'pendiente');
        expect(f[TablaCola.intentos], 1);
        expect(f[TablaCola.ultimoError], 'Servicio no disponible');
        expect(f[TablaCola.proximoIntentoUtc], '2026-11-26T12:00:02.000Z');
      },
    );

    test('no reintenta antes de que venza la espera, y sí después', () async {
      await encolarFavoritos(['atractivo_a']);
      despachador.respuesta = (_) => const Fallo(ServicioNoDisponibleFailure());
      await sincronizador.sincronizar('u1');
      despachador.enviados.clear();

      await sincronizador.sincronizar('u1');
      expect(despachador.enviados, isEmpty);

      reloj.avanzar(const Duration(seconds: 3));
      despachador.respuesta = (_) => const Exito(null);
      expect(await sincronizador.sincronizar('u1'), 1);
      expect(await entorno.filas(TablaCola.tabla), isEmpty);
    });

    test('tras 8 intentos pasa a fallida y no se reintenta sola', () async {
      await encolarFavoritos(['atractivo_a']);
      despachador.respuesta = (_) => const Fallo(ServicioNoDisponibleFailure());

      for (var i = 0; i < 8; i++) {
        await sincronizador.sincronizar('u1');
        reloj.avanzar(const Duration(minutes: 10));
      }

      final f = await fila('atractivo_a');
      expect(f[TablaCola.estado], 'fallida');
      expect(f[TablaCola.intentos], 8);
      despachador.enviados.clear();
      await sincronizador.sincronizar('u1');
      expect(despachador.enviados, isEmpty);
    });

    test('los errores no recuperables van directo a fallida', () async {
      await encolarFavoritos(['atractivo_a']);
      despachador.respuesta = (_) => const Fallo(NoAutorizadoFailure());

      await sincronizador.sincronizar('u1');

      final f = await fila('atractivo_a');
      expect(f[TablaCola.estado], 'fallida');
      expect(f[TablaCola.intentos], 1);
    });

    test('la falta de red detiene el proceso sin gastar intentos', () async {
      await encolarFavoritos(['atractivo_a', 'atractivo_b']);
      despachador.respuesta = (_) => const Fallo(SinConexionFailure());

      final enviadas = await sincronizador.sincronizar('u1');

      expect(enviadas, 0);
      expect(despachador.enviados, ['atractivo_a']);
      final f = await fila('atractivo_a');
      expect(f[TablaCola.intentos], 0);
      expect(f[TablaCola.estado], 'pendiente');
      expect((await fila('atractivo_b'))[TablaCola.estado], 'pendiente');
    });

    test('un fallo intermedio no impide enviar las siguientes', () async {
      await encolarFavoritos(['atractivo_a', 'atractivo_b']);
      despachador.respuesta = (e) => e.entidadId == 'atractivo_a'
          ? const Fallo(NoAutorizadoFailure())
          : const Exito(null);

      expect(await sincronizador.sincronizar('u1'), 1);
      expect(await entorno.filas(TablaCola.tabla), hasLength(1));
    });

    test('una llamada concurrente no procesa dos veces', () async {
      await encolarFavoritos(['atractivo_a', 'atractivo_b']);

      final resultados = await Future.wait([
        sincronizador.sincronizar('u1'),
        sincronizador.sincronizar('u1'),
      ]);

      expect(resultados.reduce((a, b) => a + b), 2);
      expect(despachador.enviados, hasLength(2));
    });

    test('iniciar recupera lo que quedó en proceso', () async {
      await encolarFavoritos(['atractivo_a']);
      await entorno.cola.reclamarSiguiente('u1', reloj.ahoraUtc());
      expect((await fila('atractivo_a'))[TablaCola.estado], 'en_proceso');

      await sincronizador.iniciar();

      expect((await fila('atractivo_a'))[TablaCola.estado], 'pendiente');
    });

    test('reclamar es condicional: no se reclama dos veces', () async {
      await encolarFavoritos(['atractivo_a']);
      final primera = await entorno.cola.reclamarSiguiente(
        'u1',
        reloj.ahoraUtc(),
      );
      final segunda = await entorno.cola.reclamarSiguiente(
        'u1',
        reloj.ahoraUtc(),
      );
      expect(primera?.entidadId, 'atractivo_a');
      expect(segunda, isNull);
    });

    test(
      'completar no borra una entrada sustituida mientras se enviaba',
      () async {
        await encolarFavoritos(['atractivo_a']);
        final reclamada = (await entorno.cola.reclamarSiguiente(
          'u1',
          reloj.ahoraUtc(),
        ))!;
        await entorno.favoritos.desmarcar(
          usuarioId: 'u1',
          atractivoId: 'atractivo_a',
          fechaUtc: reloj.ahoraUtc(),
        );

        expect(await entorno.cola.completar(reclamada.id!), isFalse);
        expect((await fila('atractivo_a'))[TablaCola.operacion], 'eliminar');
      },
    );

    test(
      'reintentarFallidas las devuelve a pendiente con 0 intentos',
      () async {
        await encolarFavoritos(['atractivo_a']);
        despachador.respuesta = (_) => const Fallo(NoAutorizadoFailure());
        await sincronizador.sincronizar('u1');
        final repo = SincronizacionRepositoryImpl(
          entorno.cola,
          sincronizador,
          reloj,
        );

        await repo.reintentarFallidas('u1');

        final f = await fila('atractivo_a');
        expect(f[TablaCola.estado], 'pendiente');
        expect(f[TablaCola.intentos], 0);
      },
    );

    test('contar separa pendientes de fallidas', () async {
      await encolarFavoritos(['atractivo_a', 'atractivo_b']);
      despachador.respuesta = (e) => e.entidadId == 'atractivo_a'
          ? const Fallo(NoAutorizadoFailure())
          : const Fallo(ServicioNoDisponibleFailure());
      await sincronizador.sincronizar('u1');

      final conteo = await entorno.cola.contar('u1');

      expect((conteo.pendientes, conteo.fallidas), (1, 1));
    });

    group('SincronizacionRepositoryImpl', () {
      late SincronizacionRepositoryImpl repo;
      setUp(() {
        repo = SincronizacionRepositoryImpl(entorno.cola, sincronizador, reloj);
      });

      test('sincronizarPendientes resume lo enviado y lo que queda', () async {
        await encolarFavoritos(['atractivo_a', 'atractivo_b']);
        despachador.respuesta = (e) => e.entidadId == 'atractivo_a'
            ? const Exito(null)
            : const Fallo(NoAutorizadoFailure());

        final r = ((await repo.sincronizarPendientes(
          'u1',
        )) as Exito<ResumenSincronizacion>).valor;

        expect((r.enviadas, r.pendientes, r.fallidas), (1, 0, 1));
      });

      test('idsPendientes lista los ids por entidad', () async {
        await encolarFavoritos(['atractivo_a', 'atractivo_b']);
        final r = await repo.idsPendientes(
          usuarioId: 'u1',
          entidad: TipoEntidadSync.favorito,
        );
        expect((r as Exito<Set<String>>).valor, {'atractivo_a', 'atractivo_b'});
      });

      test('observarPendientes emite el total y se actualiza', () async {
        await encolarFavoritos(['atractivo_a']);
        final emitidos = <int>[];
        final suscripcion = repo.observarPendientes('u1').listen(emitidos.add);
        await Future<void>.delayed(const Duration(milliseconds: 100));

        despachador.respuesta = (_) => const Exito(null);
        await sincronizador.sincronizar('u1');
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await suscripcion.cancel();

        expect(emitidos, [1, 0]);
      });
    });
  });

  test('EntradaColaModel hace ida y vuelta por SQLite', () {
    final entrada = EntradaColaModel(
      usuarioId: 'u1',
      entidad: TipoEntidadSync.visita,
      entidadId: 'v1',
      operacion: OperacionSync.crear,
      payload: '{}',
      proximoIntentoUtc: kAhoraPrueba,
      fechaCreacionUtc: kAhoraPrueba,
    );
    final vuelta = EntradaColaModel.deMap({TablaCola.id: 7, ...entrada.aMap()});
    expect(vuelta.id, 7);
    expect(vuelta.entidad, TipoEntidadSync.visita);
    expect(vuelta.estado, EstadoCola.pendiente);
    expect(vuelta.proximoIntentoUtc, kAhoraPrueba);
  });
}
