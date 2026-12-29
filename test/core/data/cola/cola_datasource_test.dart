// TC-108 / TC-119: cola de sincronización en SQLite. Estados, reclamo
// condicional, aislamiento por usuario, reemplazo por entidad y atomicidad con
// la escritura de la entidad (plan 5.2).

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/core/data/cola/entrada_cola_model.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/tipo_entidad_sync.dart';
import 'package:sqflite/sqflite.dart';

import '../../../fakes/bd_prueba.dart';
import '../../../fakes/datos_prueba.dart';
import '../../../fakes/entorno_bd.dart';

EntradaColaModel _entrada(
  String entidadId, {
  String usuarioId = 'u1',
  TipoEntidadSync entidad = TipoEntidadSync.favorito,
  OperacionSync operacion = OperacionSync.crear,
  DateTime? proximo,
  DateTime? creada,
}) => EntradaColaModel(
  usuarioId: usuarioId,
  entidad: entidad,
  entidadId: entidadId,
  operacion: operacion,
  payload: '{"id":"$entidadId"}',
  proximoIntentoUtc: proximo ?? kAhoraPrueba,
  fechaCreacionUtc: creada ?? kAhoraPrueba,
);

void main() {
  late EntornoBd entorno;

  setUp(() async {
    entorno = await EntornoBd.crear();
    await sembrarUsuario(entorno.db, id: 'u2');
  });

  tearDown(() => entorno.cerrar());

  Future<void> encolar(EntradaColaModel entrada) =>
      entorno.cola.reemplazarEn(entorno.db, entrada);

  Future<Map<String, Object?>> fila(
    String entidadId, {
    String? usuario,
  }) async => (await entorno.db.query(
    TablaCola.tabla,
    where: '${TablaCola.entidadId} = ? AND ${TablaCola.usuarioId} = ?',
    whereArgs: [entidadId, usuario ?? 'u1'],
  )).single;

  group('reclamarSiguiente', () {
    test('sin entradas devuelve null', () async {
      expect(await entorno.cola.reclamarSiguiente('u1', kAhoraPrueba), isNull);
    });

    test('respeta el orden de inserción y marca en_proceso', () async {
      await encolar(_entrada('b'));
      await encolar(_entrada('a'));

      final primera = await entorno.cola.reclamarSiguiente('u1', kAhoraPrueba);
      final segunda = await entorno.cola.reclamarSiguiente('u1', kAhoraPrueba);

      expect([primera?.entidadId, segunda?.entidadId], ['b', 'a']);
      expect((await fila('b'))[TablaCola.estado], 'en_proceso');
      expect(await entorno.cola.reclamarSiguiente('u1', kAhoraPrueba), isNull);
    });

    test('el límite de vencimiento es inclusivo (proximo <= ahora)', () async {
      await encolar(_entrada('a', proximo: kAhoraPrueba));

      expect(
        await entorno.cola.reclamarSiguiente(
          'u1',
          kAhoraPrueba.subtract(const Duration(milliseconds: 1)),
        ),
        isNull,
        reason: '1 ms antes del vencimiento no se reclama',
      );
      expect(
        (await entorno.cola.reclamarSiguiente('u1', kAhoraPrueba))?.entidadId,
        'a',
        reason: 'exactamente en el vencimiento sí',
      );
    });

    test(
      'no reclama lo fallido, lo ya en proceso ni lo de otro usuario',
      () async {
        await encolar(_entrada('fallida'));
        await encolar(_entrada('otro', usuarioId: 'u2'));
        await entorno.db.update(
          TablaCola.tabla,
          {TablaCola.estado: 'fallida'},
          where: '${TablaCola.entidadId} = ?',
          whereArgs: ['fallida'],
        );

        expect(
          await entorno.cola.reclamarSiguiente('u1', kAhoraPrueba),
          isNull,
        );
        expect(
          (await entorno.cola.reclamarSiguiente('u2', kAhoraPrueba))?.entidadId,
          'otro',
        );
      },
    );

    test('dos reclamos simultáneos nunca entregan la misma entrada', () async {
      for (var i = 0; i < 10; i++) {
        await encolar(_entrada('e$i'));
      }

      final reclamadas = await Future.wait([
        for (var i = 0; i < 25; i++)
          entorno.cola.reclamarSiguiente('u1', kAhoraPrueba),
      ]);

      final ids = reclamadas.whereType<EntradaColaModel>().map((e) => e.id);
      expect(ids.toSet(), hasLength(ids.length), reason: 'sin duplicados');
      expect(ids, hasLength(10), reason: 'se reparten todas las entradas');
    });
  });

  group('transiciones de estado solo desde en_proceso', () {
    test(
      'reprogramar y marcarFallida no afectan a una entrada pendiente',
      () async {
        await encolar(_entrada('a'));
        final id = (await fila('a'))[TablaCola.id]! as int;

        await entorno.cola.reprogramar(
          id,
          intentos: 3,
          proximoIntentoUtc: kAhoraPrueba.add(const Duration(hours: 1)),
          error: 'x',
        );
        await entorno.cola.marcarFallida(id, intentos: 9, error: 'y');

        final f = await fila('a');
        expect(f[TablaCola.estado], 'pendiente');
        expect(f[TablaCola.intentos], 0);
        expect(f[TablaCola.ultimoError], isNull);
      },
    );

    test(
      'reprogramar devuelve a pendiente con intentos, espera y error',
      () async {
        await encolar(_entrada('a'));
        final entrada = (await entorno.cola.reclamarSiguiente(
          'u1',
          kAhoraPrueba,
        ))!;
        final proximo = kAhoraPrueba.add(const Duration(seconds: 8));

        await entorno.cola.reprogramar(
          entrada.id!,
          intentos: 3,
          proximoIntentoUtc: proximo,
          error: 'Servicio no disponible',
        );

        final f = await fila('a');
        expect(f[TablaCola.estado], 'pendiente');
        expect(f[TablaCola.intentos], 3);
        expect(f[TablaCola.proximoIntentoUtc], '2026-11-26T12:00:08.000Z');
        expect(f[TablaCola.ultimoError], 'Servicio no disponible');
      },
    );

    test('marcarFallida deja la entrada fuera del reclamo', () async {
      await encolar(_entrada('a'));
      final entrada = (await entorno.cola.reclamarSiguiente(
        'u1',
        kAhoraPrueba,
      ))!;

      await entorno.cola.marcarFallida(entrada.id!, intentos: 8, error: 'x');

      expect((await fila('a'))[TablaCola.estado], 'fallida');
      expect(await entorno.cola.reclamarSiguiente('u1', kAhoraPrueba), isNull);
    });

    test('completar borra solo si sigue en proceso', () async {
      await encolar(_entrada('a'));
      final id = (await fila('a'))[TablaCola.id]! as int;

      expect(await entorno.cola.completar(id), isFalse, reason: 'pendiente');
      expect(
        await entorno.cola.completar(9999),
        isFalse,
        reason: 'inexistente',
      );
      await entorno.cola.reclamarSiguiente('u1', kAhoraPrueba);
      expect(await entorno.cola.completar(id), isTrue);
      expect(await entorno.filas(TablaCola.tabla), isEmpty);
    });
  });

  group('recuperarEnProceso y reintentarFallidas', () {
    test(
      'recuperarEnProceso afecta a todos los usuarios y solo a en_proceso',
      () async {
        await encolar(_entrada('a'));
        await encolar(_entrada('b', usuarioId: 'u2'));
        await encolar(_entrada('c'));
        await entorno.cola.reclamarSiguiente('u1', kAhoraPrueba);
        await entorno.cola.reclamarSiguiente('u2', kAhoraPrueba);
        final fallida = (await fila('c'))[TablaCola.id]! as int;
        await entorno.db.update(
          TablaCola.tabla,
          {TablaCola.estado: 'fallida'},
          where: '${TablaCola.id} = ?',
          whereArgs: [fallida],
        );

        await entorno.cola.recuperarEnProceso(
          kAhoraPrueba,
          kAhoraPrueba.add(const Duration(days: 365)),
        );

        expect((await fila('a'))[TablaCola.estado], 'pendiente');
        expect((await fila('b', usuario: 'u2'))[TablaCola.estado], 'pendiente');
        expect((await fila('c'))[TablaCola.estado], 'fallida');
      },
    );

    test('reintentarFallidas solo toca las fallidas del usuario', () async {
      await encolar(_entrada('a'));
      await encolar(_entrada('b'));
      await encolar(_entrada('c', usuarioId: 'u2'));
      await entorno.db.update(TablaCola.tabla, {
        TablaCola.estado: 'fallida',
        TablaCola.intentos: 8,
      }, where: "${TablaCola.entidadId} IN ('a', 'c')");
      final ahora = kAhoraPrueba.add(const Duration(minutes: 5));

      await entorno.cola.reintentarFallidas('u1', ahora);

      final a = await fila('a');
      expect(a[TablaCola.estado], 'pendiente');
      expect(a[TablaCola.intentos], 0);
      expect(a[TablaCola.proximoIntentoUtc], '2026-11-26T12:05:00.000Z');
      expect((await fila('b'))[TablaCola.estado], 'pendiente');
      final otroUsuario = await fila('c', usuario: 'u2');
      expect(otroUsuario[TablaCola.estado], 'fallida');
      expect(otroUsuario[TablaCola.intentos], 8);
    });

    test('reintentarFallidas sin fallidas es inocuo', () async {
      await encolar(_entrada('a'));

      await entorno.cola.reintentarFallidas('u1', kAhoraPrueba);

      expect(await entorno.filas(TablaCola.tabla), hasLength(1));
    });
  });

  group('contar e idsPorEntidad', () {
    test('cola vacía: ceros y conjunto vacío', () async {
      final conteo = await entorno.cola.contar('u1');
      expect((conteo.pendientes, conteo.fallidas), (0, 0));
      expect(
        await entorno.cola.idsPorEntidad('u1', TipoEntidadSync.visita),
        isEmpty,
      );
    });

    test('en_proceso cuenta como pendiente y no se mezclan usuarios', () async {
      await encolar(_entrada('a'));
      await encolar(_entrada('b'));
      await encolar(_entrada('c', usuarioId: 'u2'));
      await entorno.cola.reclamarSiguiente('u1', kAhoraPrueba);

      final conteo = await entorno.cola.contar('u1');

      expect((conteo.pendientes, conteo.fallidas), (2, 0));
    });

    test(
      'idsPorEntidad filtra por entidad y usuario, en cualquier estado',
      () async {
        await encolar(_entrada('f1'));
        await encolar(_entrada('v1', entidad: TipoEntidadSync.visita));
        await encolar(_entrada('f2', usuarioId: 'u2'));
        await entorno.cola.reclamarSiguiente('u1', kAhoraPrueba);

        expect(
          await entorno.cola.idsPorEntidad('u1', TipoEntidadSync.favorito),
          {'f1'},
        );
        expect(await entorno.cola.idsPorEntidad('u1', TipoEntidadSync.visita), {
          'v1',
        });
        expect(
          await entorno.cola.idsPorEntidad(
            'u1',
            TipoEntidadSync.reconocimiento,
          ),
          isEmpty,
        );
      },
    );
  });

  group('reemplazarEn', () {
    test(
      'sustituye la operación vigente: id nuevo, intentos y estado a cero',
      () async {
        await encolar(_entrada('a'));
        final original = (await entorno.cola.reclamarSiguiente(
          'u1',
          kAhoraPrueba,
        ))!;
        await entorno.cola.reprogramar(
          original.id!,
          intentos: 5,
          proximoIntentoUtc: kAhoraPrueba,
          error: 'x',
        );

        await encolar(_entrada('a', operacion: OperacionSync.eliminar));

        final f = await fila('a');
        expect(f[TablaCola.operacion], 'eliminar');
        expect(f[TablaCola.intentos], 0);
        expect(f[TablaCola.estado], 'pendiente');
        expect(f[TablaCola.ultimoError], isNull);
        expect(f[TablaCola.id], isNot(original.id));
        expect(await entorno.filas(TablaCola.tabla), hasLength(1));
      },
    );

    test('también sustituye una entrada fallida', () async {
      await encolar(_entrada('a'));
      await entorno.db.update(TablaCola.tabla, {TablaCola.estado: 'fallida'});

      await encolar(_entrada('a', operacion: OperacionSync.eliminar));

      expect((await fila('a'))[TablaCola.estado], 'pendiente');
    });

    test(
      'el mismo entidad_id de usuarios o entidades distintas convive',
      () async {
        await encolar(_entrada('x'));
        await encolar(_entrada('x', usuarioId: 'u2'));
        await encolar(_entrada('x', entidad: TipoEntidadSync.visita));

        expect(await entorno.filas(TablaCola.tabla), hasLength(3));
      },
    );

    test(
      'si falla el INSERT dentro de la transacción, el DELETE se revierte',
      () async {
        await encolar(_entrada('a'));

        await expectLater(
          entorno.db.transaction((txn) async {
            await entorno.cola.reemplazarEn(
              txn,
              _entrada('a', operacion: OperacionSync.eliminar),
            );
            throw StateError('fallo posterior');
          }),
          throwsStateError,
        );

        expect((await fila('a'))[TablaCola.operacion], 'crear');
      },
    );

    test('un usuario inexistente viola la clave foránea', () async {
      await expectLater(
        encolar(_entrada('a', usuarioId: 'fantasma')),
        throwsA(isA<DatabaseException>()),
      );
    });
  });

  group('atomicidad entidad + cola', () {
    Future<void> prohibirInsertEnCola() => entorno.db.execute(
      'CREATE TRIGGER bloquear_cola BEFORE INSERT ON cola_sincronizacion '
      "BEGIN SELECT RAISE(ABORT, 'cola bloqueada'); END",
    );

    test(
      'visita: si no se puede encolar, tampoco se guarda la visita',
      () async {
        await prohibirInsertEnCola();

        await expectLater(
          entorno.visitas.registrar(
            visitaPrueba(),
            ventanaDesdeUtc: kAhoraPrueba.subtract(const Duration(hours: 24)),
          ),
          throwsA(isA<DatabaseException>()),
        );

        expect(await entorno.filas(TablaVisita.tabla), isEmpty);
      },
    );

    test('favorito: si no se puede encolar, tampoco se marca', () async {
      await prohibirInsertEnCola();

      await expectLater(
        entorno.favoritos.marcar(favoritoPrueba()),
        throwsA(isA<DatabaseException>()),
      );

      expect(await entorno.filas(TablaFavorito.tabla), isEmpty);
    });

    test('reconocimiento: si no se puede encolar, tampoco se guarda', () async {
      await prohibirInsertEnCola();

      await expectLater(
        entorno.reconocimientos.registrar(reconocimientoPrueba()),
        throwsA(isA<DatabaseException>()),
      );

      expect(await entorno.filas(TablaReconocimiento.tabla), isEmpty);
    });

    test('desmarcar y eliminar visita: el borrado se revierte si falla la cola', () async {
      await entorno.favoritos.marcar(favoritoPrueba());
      await entorno.visitas.registrar(
        visitaPrueba(),
        ventanaDesdeUtc: kAhoraPrueba.subtract(const Duration(hours: 24)),
      );
      await entorno.db.execute(
        'CREATE TRIGGER bloquear_borrado BEFORE DELETE ON cola_sincronizacion '
        "BEGIN SELECT RAISE(ABORT, 'borrado bloqueado'); END",
      );

      await expectLater(
        entorno.favoritos.desmarcar(
          usuarioId: 'u1',
          atractivoId: 'atractivo_uno',
          fechaUtc: kAhoraPrueba,
        ),
        throwsA(isA<DatabaseException>()),
      );
      await expectLater(
        entorno.visitas.eliminar(
          usuarioId: 'u1',
          visitaId: 'v1',
          ahoraUtc: kAhoraPrueba,
        ),
        throwsA(isA<DatabaseException>()),
      );

      expect(await entorno.filas(TablaFavorito.tabla), hasLength(1));
      expect(await entorno.filas(TablaVisita.tabla), hasLength(1));
    });
  });

  group('observarTotal', () {
    test('emite el total inicial y uno por cada cambio avisado', () async {
      final emitidos = <int>[];
      final suscripcion = entorno.cola.observarTotal('u1').listen(emitidos.add);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      await encolar(_entrada('a'));
      entorno.cola.avisarCambio();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await suscripcion.cancel();

      expect(emitidos, [0, 1]);
    });

    test('cuenta también las fallidas y excluye a otros usuarios', () async {
      await encolar(_entrada('a'));
      await encolar(_entrada('b', usuarioId: 'u2'));
      await entorno.db.update(
        TablaCola.tabla,
        {TablaCola.estado: 'fallida'},
        where: '${TablaCola.usuarioId} = ?',
        whereArgs: ['u1'],
      );

      expect(await entorno.cola.observarTotal('u1').first, 1);
    });

    test('cancelar la suscripción cierra el flujo sin fugas', () async {
      final flujo = entorno.cola.observarTotal('u1');
      final emitidos = <int>[];
      final suscripcion = flujo.listen(emitidos.add);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final antes = emitidos.length;

      await suscripcion.cancel();

      // Un aviso posterior no debe lanzar ni emitir en un flujo cancelado.
      expect(entorno.cola.avisarCambio, returnsNormally);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(emitidos, hasLength(antes));
    });

    test(
      'si la base se cierra, el flujo emite el error en lugar de colgarse',
      () async {
        final otro = await EntornoBd.crear();
        final errores = <Object>[];
        final suscripcion = otro.cola
            .observarTotal('u1')
            .listen((_) {}, onError: errores.add);
        await Future<void>.delayed(const Duration(milliseconds: 30));

        await otro.db.close();
        otro.cola.avisarCambio();
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await suscripcion.cancel();
        await otro.cola.cerrar();

        expect(errores, isNotEmpty);
        expect(errores.first, isA<DatabaseException>());
      },
    );

    test('dos observadores reciben avisos independientes', () async {
      final a = <int>[];
      final b = <int>[];
      final sa = entorno.cola.observarTotal('u1').listen(a.add);
      final sb = entorno.cola.observarTotal('u2').listen(b.add);
      await Future<void>.delayed(const Duration(milliseconds: 30));

      await encolar(_entrada('x'));
      entorno.cola.avisarCambio();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await sa.cancel();
      await sb.cancel();

      expect(a, [0, 1]);
      expect(b, [0, 0]);
    });
  });
}
