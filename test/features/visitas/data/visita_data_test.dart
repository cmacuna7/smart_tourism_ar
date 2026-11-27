// Atomicidad de la ventana de 24 h (plan 5.2, RF-08-E04).
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/pagina.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/visitas/data/models/visita_model.dart';
import 'package:smart_tourism_ar/features/visitas/data/repositories/visita_repository_impl.dart';
import 'package:smart_tourism_ar/features/visitas/domain/entities/visita.dart';

import '../../../fakes/datos_prueba.dart';
import '../../../fakes/entorno_bd.dart';
import '../../../fakes/reloj_fijo.dart';

void main() {
  late EntornoBd entorno;
  late VisitaRepositoryImpl repo;
  final desde = kAhoraPrueba.subtract(const Duration(hours: 24));

  setUp(() async {
    entorno = await EntornoBd.crear();
    repo = VisitaRepositoryImpl(entorno.visitas, RelojFijo());
  });

  tearDown(() => entorno.cerrar());

  Future<bool> registrar(Visita visita) async {
    final r = await repo.registrar(visita, ventanaDesdeUtc: desde);
    return (r as Exito<bool>).valor;
  }

  test(
    'inserta la visita y encola la operación en la misma transacción',
    () async {
      expect(await registrar(visitaPrueba()), isTrue);

      final visitas = await entorno.filas(TablaVisita.tabla);
      expect(visitas, hasLength(1));
      final cola = (await entorno.filas(TablaCola.tabla)).single;
      expect(cola[TablaCola.entidad], 'visita');
      expect(cola[TablaCola.entidadId], 'v1');
      expect(cola[TablaCola.operacion], 'crear');
      expect(cola[TablaCola.estado], 'pendiente');
      final payload = jsonDecode(cola[TablaCola.payload]! as String) as Map;
      expect(payload['atractivoId'], 'atractivo_uno');
      expect(payload['fechaUtc'], '2026-11-26T12:00:00.000Z');
    },
  );

  test('dos registros dentro de la ventana: solo una inserción', () async {
    final primera = await registrar(visitaPrueba());
    final segunda = await registrar(
      visitaPrueba(id: 'v2', fecha: kAhoraPrueba.add(const Duration(hours: 1))),
    );

    expect([primera, segunda], [true, false]);
    expect(await entorno.filas(TablaVisita.tabla), hasLength(1));
    expect(await entorno.filas(TablaCola.tabla), hasLength(1));
  });

  test('llamadas concurrentes: exactamente una inserta', () async {
    final resultados = await Future.wait([
      for (var i = 0; i < 5; i++) registrar(visitaPrueba(id: 'v$i')),
    ]);

    expect(resultados.where((r) => r), hasLength(1));
    expect(await entorno.filas(TablaVisita.tabla), hasLength(1));
    expect(await entorno.filas(TablaCola.tabla), hasLength(1));
  });

  test('es idempotente por id: repetir la misma visita no duplica', () async {
    final visita = visitaPrueba();
    expect(await registrar(visita), isTrue);
    expect(await registrar(visita), isFalse);
    expect(await entorno.filas(TablaVisita.tabla), hasLength(1));
    expect(await entorno.filas(TablaCola.tabla), hasLength(1));
  });

  test('el mismo id con la ventana ya vencida tampoco duplica', () async {
    final visita = visitaPrueba(
      fecha: kAhoraPrueba.subtract(const Duration(days: 3)),
    );
    expect(await registrar(visita), isTrue);
    expect(await registrar(visita), isFalse);
    expect(await entorno.filas(TablaVisita.tabla), hasLength(1));
  });

  test('una visita anterior a la ventana permite registrar otra', () async {
    await registrar(
      visitaPrueba(
        id: 'vieja',
        fecha: desde.subtract(const Duration(seconds: 1)),
      ),
    );
    expect(await registrar(visitaPrueba(id: 'nueva')), isTrue);
    expect(await entorno.filas(TablaVisita.tabla), hasLength(2));
  });

  test('el límite de la ventana es inclusivo (fecha >= desde)', () async {
    await registrar(visitaPrueba(id: 'borde', fecha: desde));
    expect(await registrar(visitaPrueba(id: 'otra')), isFalse);
  });

  test('otro atractivo o usuario no se ve afectado', () async {
    await entorno.atractivos.aplicarLote([
      atractivoPrueba(id: 'otro_atractivo'),
    ], sincronizadoUtc: kAhoraPrueba);
    await registrar(visitaPrueba());
    expect(
      await registrar(visitaPrueba(id: 'v2', atractivoId: 'otro_atractivo')),
      isTrue,
    );
  });

  test(
    'una violación de clave foránea falla y no deja nada a medias',
    () async {
      final resultado = await repo.registrar(
        visitaPrueba(atractivoId: 'no_existe'),
        ventanaDesdeUtc: desde,
      );

      expect((resultado as Fallo).failure, isA<AlmacenamientoFailure>());
      expect(await entorno.filas(TablaVisita.tabla), isEmpty);
      expect(await entorno.filas(TablaCola.tabla), isEmpty);
    },
  );

  test('obtenerUltima devuelve la visita más reciente del atractivo', () async {
    await registrar(
      visitaPrueba(fecha: desde.subtract(const Duration(days: 2))),
    );
    await registrar(visitaPrueba(id: 'v2'));

    final ultima = ((await repo.obtenerUltima(
      usuarioId: 'u1',
      atractivoId: 'atractivo_uno',
    )) as Exito<Visita?>).valor;
    expect(ultima?.id, 'v2');

    final ninguna = ((await repo.obtenerUltima(
      usuarioId: 'u1',
      atractivoId: 'otro',
    )) as Exito<Visita?>).valor;
    expect(ninguna, isNull);
  });

  group('listar', () {
    setUp(() async {
      for (var i = 0; i < 5; i++) {
        await entorno.visitas.registrar(
          visitaPrueba(
            id: 'v$i',
            fecha: kAhoraPrueba.subtract(Duration(days: 10 * i)),
          ),
          ventanaDesdeUtc: kAhoraPrueba.add(const Duration(days: 1)),
        );
      }
    });

    test('pagina de más reciente a más antigua con cursor', () async {
      final p1 = ((await repo.listar(
        usuarioId: 'u1',
        limite: 2,
      )) as Exito<Pagina<Visita>>).valor;
      expect(p1.elementos.map((v) => v.id), ['v0', 'v1']);
      expect(p1.cursorSiguiente, isNotNull);

      final p2 = ((await repo.listar(
        usuarioId: 'u1',
        limite: 2,
        cursor: p1.cursorSiguiente,
      )) as Exito<Pagina<Visita>>).valor;
      expect(p2.elementos.map((v) => v.id), ['v2', 'v3']);

      final p3 = ((await repo.listar(
        usuarioId: 'u1',
        limite: 2,
        cursor: p2.cursorSiguiente,
      )) as Exito<Pagina<Visita>>).valor;
      expect(p3.elementos.map((v) => v.id), ['v4']);
      expect(p3.cursorSiguiente, isNull);
    });

    test('un cursor corrupto devuelve DatosInvalidos', () async {
      final r = await repo.listar(usuarioId: 'u1', cursor: 'roto');
      expect((r as Fallo).failure, isA<DatosInvalidosFailure>());
    });

    test('no mezcla visitas de otros usuarios', () async {
      final r = ((await repo.listar(
        usuarioId: 'otro',
      )) as Exito<Pagina<Visita>>).valor;
      expect(r.elementos, isEmpty);
    });
  });

  group('eliminar', () {
    test('borra la visita y encola la eliminación remota', () async {
      await registrar(visitaPrueba());
      final r = await repo.eliminar(usuarioId: 'u1', visitaId: 'v1');
      expect(r, isA<Exito<void>>());
      expect(await entorno.filas(TablaVisita.tabla), isEmpty);
      final cola = (await entorno.filas(TablaCola.tabla)).single;
      expect(cola[TablaCola.operacion], 'eliminar');
      expect(cola[TablaCola.entidadId], 'v1');
    });

    test('es idempotente y respeta al propietario', () async {
      await registrar(visitaPrueba());
      await repo.eliminar(usuarioId: 'intruso', visitaId: 'v1');
      expect(await entorno.filas(TablaVisita.tabla), hasLength(1));
      await repo.eliminar(usuarioId: 'u1', visitaId: 'no_existe');
      expect(await entorno.filas(TablaCola.tabla), hasLength(1));
    });
  });

  group('VisitaModel', () {
    test('ida y vuelta por SQLite', () {
      final visita = visitaPrueba(reconocimientoId: 'r1');
      final vuelta = VisitaModel.deMap(VisitaModel.aMap(visita));
      expect(vuelta.id, visita.id);
      expect(vuelta.origen, OrigenVisita.reconocimiento);
      expect(vuelta.reconocimientoId, 'r1');
      expect(vuelta.fechaUtc, visita.fechaUtc);
    });

    test('el payload omite reconocimientoId nulo', () {
      expect(
        VisitaModel.aJson(visitaPrueba()).containsKey('reconocimientoId'),
        isFalse,
      );
      expect(
        VisitaModel.aJson(visitaPrueba(reconocimientoId: 'r')),
        containsPair('origen', 'reconocimiento'),
      );
    });

    test('una fila con tipos inválidos lanza FormatException', () {
      expect(
        () => VisitaModel.deMap({
          ...VisitaModel.aMap(visitaPrueba()),
          TablaVisita.origen: 'otro',
        }),
        throwsFormatException,
      );
    });
  });
}
