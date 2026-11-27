// TC-073 / TC-070 / TC-071 (RF-08, S-03): ventana de 24 h de punta a punta,
// `RegistrarVisita` + `VisitaRepositoryImpl` + SQLite real, con límites a 1 ms,
// ids repetidos y llamadas concurrentes.
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/core/domain/puertos/generador_ids.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/visitas/data/repositories/visita_repository_impl.dart';
import 'package:smart_tourism_ar/features/visitas/domain/entities/visita.dart';
import 'package:smart_tourism_ar/features/visitas/domain/usecases/registrar_visita.dart';
import 'package:smart_tourism_ar/features/visitas/domain/value_objects/resultado_registro_visita.dart';

import '../../../fakes/bd_prueba.dart';
import '../../../fakes/datos_prueba.dart';
import '../../../fakes/entorno_bd.dart';
import '../../../fakes/generador_ids_secuencial.dart';
import '../../../fakes/mocks.dart';
import '../../../fakes/reloj_fijo.dart';

void main() {
  const ventana = Duration(hours: 24);
  late EntornoBd entorno;
  late RelojFijo reloj;
  late AuthRepositoryMock auth;
  late VisitaRepositoryImpl repo;
  late RegistrarVisita registrar;

  setUp(() async {
    entorno = await EntornoBd.crear(
      atractivos: [
        atractivoPrueba(),
        for (var i = 0; i < 30; i++) atractivoPrueba(id: 'atractivo_$i'),
      ],
    );
    await sembrarUsuario(entorno.db, id: 'u2');
    reloj = RelojFijo();
    auth = AuthRepositoryMock();
    when(() => auth.usuarioActual).thenReturn(usuarioPrueba());
    repo = VisitaRepositoryImpl(entorno.visitas, reloj);
    registrar = RegistrarVisita(auth, repo, reloj, GeneradorIdsSecuencial('v'));
  });

  tearDown(() => entorno.cerrar());

  Future<ResultadoRegistroVisita> llamar([
    String atractivo = 'atractivo_uno',
  ]) async => ((await registrar(
    atractivoId: atractivo,
  )) as Exito<ResultadoRegistroVisita>).valor;

  Future<int> visitasEnBd([String? atractivo]) async => (await entorno.db.query(
    TablaVisita.tabla,
    where: atractivo == null ? null : '${TablaVisita.atractivoId} = ?',
    whereArgs: atractivo == null ? null : [atractivo],
  )).length;

  group('límites exactos de la ventana de 24 h', () {
    test('1 ms antes de cumplirse las 24 h todavía es duplicada', () async {
      final primera = await llamar();
      reloj.avanzar(ventana - const Duration(milliseconds: 1));

      final segunda = await llamar();

      expect(primera, isA<VisitaRegistrada>());
      expect(segunda, isA<YaRegistradaRecientemente>());
      expect(segunda.visita.id, primera.visita.id);
      expect(await visitasEnBd(), 1);
    });

    test(
      'exactamente a las 24 h sigue siendo duplicada (fecha >= desde)',
      () async {
        await llamar();
        reloj.avanzar(ventana);

        expect(await llamar(), isA<YaRegistradaRecientemente>());
        expect(await visitasEnBd(), 1);
      },
    );

    test('1 ms después de las 24 h se registra una nueva', () async {
      final primera = await llamar();
      reloj.avanzar(ventana + const Duration(milliseconds: 1));

      final segunda = await llamar();

      expect(segunda, isA<VisitaRegistrada>());
      expect(segunda.visita.id, isNot(primera.visita.id));
      expect(await visitasEnBd(), 2);
    });

    test(
      'la ventana se mide desde la visita más reciente, no desde la primera',
      () async {
        await llamar();
        reloj.avanzar(ventana + const Duration(seconds: 1));
        final segunda = await llamar();
        reloj.avanzar(const Duration(hours: 23));

        final tercera = await llamar();

        expect(tercera, isA<YaRegistradaRecientemente>());
        expect(tercera.visita.id, segunda.visita.id);
        expect(await visitasEnBd(), 2);
      },
    );

    test(
      'la visita previa devuelta es la más reciente de la ventana',
      () async {
        await llamar();
        reloj.avanzar(ventana + const Duration(seconds: 1));
        final reciente = await llamar();
        reloj.avanzar(const Duration(hours: 1));

        expect((await llamar()).visita.id, reciente.visita.id);
      },
    );

    test(
      'tras eliminar la visita, se puede registrar otra de inmediato',
      () async {
        final primera = await llamar();
        await repo.eliminar(usuarioId: 'u1', visitaId: primera.visita.id);

        final segunda = await llamar();

        expect(segunda, isA<VisitaRegistrada>());
        expect(await visitasEnBd(), 1);
      },
    );

    test(
      'atractivos y usuarios distintos tienen ventanas independientes',
      () async {
        await llamar('atractivo_1');

        expect(await llamar('atractivo_2'), isA<VisitaRegistrada>());
        when(() => auth.usuarioActual).thenReturn(usuarioPrueba(id: 'u2'));
        expect(await llamar('atractivo_1'), isA<VisitaRegistrada>());
        expect(await visitasEnBd(), 3);
      },
    );
  });

  group('encolado y errores', () {
    test(
      'cada visita nueva deja exactamente una operación crear en la cola',
      () async {
        final primera = await llamar();
        await llamar();
        reloj.avanzar(ventana + const Duration(minutes: 1));
        final tercera = await llamar();

        final cola = await entorno.filas(TablaCola.tabla);
        expect(cola.map((f) => f[TablaCola.entidadId]).toSet(), {
          primera.visita.id,
          tercera.visita.id,
        });
        expect(cola.map((f) => f[TablaCola.operacion]).toSet(), {'crear'});
      },
    );

    test(
      'con reconocimientoId existente el origen es reconocimiento',
      () async {
        await entorno.reconocimientos.registrar(reconocimientoPrueba());

        final r = await registrar(
          atractivoId: 'atractivo_uno',
          reconocimientoId: 'r1',
        );

        final visita = ((r as Exito<ResultadoRegistroVisita>).valor).visita;
        expect(visita.origen, OrigenVisita.reconocimiento);
        final fila = (await entorno.filas(TablaVisita.tabla)).single;
        expect(fila[TablaVisita.reconocimientoId], 'r1');
        expect(fila[TablaVisita.origen], 'reconocimiento');
      },
    );

    test(
      'con reconocimientoId inexistente falla por clave foránea y no deja cola',
      () async {
        final r = await registrar(
          atractivoId: 'atractivo_uno',
          reconocimientoId: 'fantasma',
        );

        expect((r as Fallo).failure, isA<AlmacenamientoFailure>());
        expect(await entorno.filas(TablaVisita.tabla), isEmpty);
        expect(await entorno.filas(TablaCola.tabla), isEmpty);
      },
    );

    test('un atractivo inexistente falla sin dejar visita ni cola', () async {
      final r = await registrar(atractivoId: 'no_existe');

      expect((r as Fallo).failure, isA<AlmacenamientoFailure>());
      expect(await entorno.filas(TablaVisita.tabla), isEmpty);
      expect(await entorno.filas(TablaCola.tabla), isEmpty);
    });

    test('un id repetido para otro atractivo no inserta y el caso de uso falla de forma controlada', () async {
      final caso = RegistrarVisita(auth, repo, reloj, _IdFijo('mismo'));
      await caso(atractivoId: 'atractivo_1');

      final r = await caso(atractivoId: 'atractivo_2');

      // El id ya existe (de otro atractivo): no se duplica la PK y no hay
      // visita previa de atractivo_2 que devolver.
      expect((r as Fallo).failure, isA<DesconocidoFailure>());
      expect(await visitasEnBd(), 1);
    });
  });

  group('concurrencia (misma conexión SQLite)', () {
    test('20 llamadas simultáneas al mismo atractivo: 1 registrada y 19 duplicadas', () async {
      final resultados = await Future.wait([
        for (var i = 0; i < 20; i++) llamar(),
      ]);

      expect(resultados.whereType<VisitaRegistrada>(), hasLength(1));
      expect(resultados.whereType<YaRegistradaRecientemente>(), hasLength(19));
      expect(resultados.map((r) => r.visita.id).toSet(), hasLength(1));
      expect(await visitasEnBd(), 1);
      expect(await entorno.filas(TablaCola.tabla), hasLength(1));
    });

    test('20 atractivos distintos en paralelo: 20 visitas y 20 operaciones, sin bloqueos', () async {
      final resultados = await Future.wait([
        for (var i = 0; i < 20; i++) llamar('atractivo_$i'),
      ]);

      expect(resultados.whereType<VisitaRegistrada>(), hasLength(20));
      expect(await visitasEnBd(), 20);
      expect(await entorno.filas(TablaCola.tabla), hasLength(20));
    });

    test('mezcla de distintos y repetidos: una por atractivo', () async {
      final resultados = await Future.wait([
        for (var i = 0; i < 40; i++) llamar('atractivo_${i % 8}'),
      ]);

      expect(resultados.whereType<VisitaRegistrada>(), hasLength(8));
      expect(resultados.whereType<YaRegistradaRecientemente>(), hasLength(32));
      expect(await visitasEnBd(), 8);
    });

    test('el mismo id repetido en paralelo inserta una sola vez', () async {
      final ids = [
        for (var i = 0; i < 15; i++)
          repo.registrar(
            visitaPrueba(id: 'repetida'),
            ventanaDesdeUtc: kAhoraPrueba.subtract(ventana),
          ),
      ];

      final resultados = (await Future.wait(ids)).cast<Exito<bool>>();

      expect(resultados.where((r) => r.valor), hasLength(1));
      expect(await visitasEnBd(), 1);
      expect(await entorno.filas(TablaCola.tabla), hasLength(1));
    });

    test('registrar y eliminar en paralelo dejan la cola consistente con las visitas', () async {
      final primera = await llamar();
      await Future.wait([
        repo.eliminar(usuarioId: 'u1', visitaId: primera.visita.id),
        llamar('atractivo_1'),
        llamar('atractivo_2'),
      ]);

      final visitas = (await entorno.filas(TablaVisita.tabla))
          .map((f) => f[TablaVisita.id])
          .toSet();
      final crear = (await entorno.filas(TablaCola.tabla))
          .where((f) => f[TablaCola.operacion] == 'crear')
          .map((f) => f[TablaCola.entidadId])
          .toSet();
      expect(
        crear,
        visitas,
        reason: 'toda visita viva tiene su crear pendiente',
      );
    });
  });
}

class _IdFijo implements GeneradorIds {
  _IdFijo(this.valor);
  final String valor;

  @override
  String nuevo() => valor;
}
