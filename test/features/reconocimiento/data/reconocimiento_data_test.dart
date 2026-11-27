import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/pagina.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/reconocimiento/data/models/reconocimiento_model.dart';
import 'package:smart_tourism_ar/features/reconocimiento/data/repositories/reconocimiento_repository_impl.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/entities/reconocimiento.dart';

import '../../../fakes/datos_prueba.dart';
import '../../../fakes/entorno_bd.dart';

void main() {
  late EntornoBd entorno;
  late ReconocimientoRepositoryImpl repo;

  setUp(() async {
    entorno = await EntornoBd.crear();
    repo = ReconocimientoRepositoryImpl(entorno.reconocimientos);
  });

  tearDown(() => entorno.cerrar());

  test('registrar guarda el reconocimiento y lo encola', () async {
    final r = await repo.registrar(reconocimientoPrueba());

    expect(r, isA<Exito<void>>());
    final fila = (await entorno.filas(TablaReconocimiento.tabla)).single;
    expect(fila[TablaReconocimiento.confianza], 0.93);
    final cola = (await entorno.filas(TablaCola.tabla)).single;
    expect(cola[TablaCola.entidad], 'reconocimiento');
    expect(cola[TablaCola.entidadId], 'r1');
    expect(cola[TablaCola.operacion], 'crear');
  });

  test('es idempotente por id', () async {
    await repo.registrar(reconocimientoPrueba());
    await repo.registrar(reconocimientoPrueba());
    expect(await entorno.filas(TablaReconocimiento.tabla), hasLength(1));
    expect(await entorno.filas(TablaCola.tabla), hasLength(1));
  });

  test('un atractivo inexistente falla y no deja cola', () async {
    final r = await repo.registrar(reconocimientoPrueba(atractivoId: 'nada'));
    expect((r as Fallo).failure, isA<AlmacenamientoFailure>());
    expect(await entorno.filas(TablaCola.tabla), isEmpty);
  });

  test('listar pagina por fecha descendente', () async {
    for (var i = 0; i < 3; i++) {
      await repo.registrar(
        reconocimientoPrueba(
          id: 'r$i',
          fecha: kAhoraPrueba.add(Duration(minutes: i)),
        ),
      );
    }
    final p1 = ((await repo.listar(
      usuarioId: 'u1',
      limite: 2,
    )) as Exito<Pagina<Reconocimiento>>).valor;
    expect(p1.elementos.map((r) => r.id), ['r2', 'r1']);
    final p2 = ((await repo.listar(
      usuarioId: 'u1',
      limite: 2,
      cursor: p1.cursorSiguiente,
    )) as Exito<Pagina<Reconocimiento>>).valor;
    expect(p2.elementos.map((r) => r.id), ['r0']);
    expect(p2.cursorSiguiente, isNull);
  });

  test('ReconocimientoModel: ida y vuelta y payload', () {
    final r = reconocimientoPrueba();
    final vuelta = ReconocimientoModel.deMap(ReconocimientoModel.aMap(r));
    expect(vuelta.confianza, 0.93);
    expect(vuelta.umbralAplicado, 0.8);
    expect(vuelta.versionModelo, '1.0.0');
    expect(vuelta.fechaUtc, r.fechaUtc);
    expect(
      ReconocimientoModel.aJson(r),
      containsPair('etiqueta', 'atractivo_uno'),
    );
    expect(ReconocimientoModel.aJson(r).containsKey('id'), isFalse);
  });
}
