import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/pagina.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/favoritos/data/models/favorito_model.dart';
import 'package:smart_tourism_ar/features/favoritos/data/repositories/favorito_repository_impl.dart';
import 'package:smart_tourism_ar/features/favoritos/domain/entities/favorito.dart';

import '../../../fakes/datos_prueba.dart';
import '../../../fakes/entorno_bd.dart';

void main() {
  late EntornoBd entorno;
  late FavoritoRepositoryImpl repo;

  setUp(() async {
    entorno = await EntornoBd.crear(
      atractivos: [
        atractivoPrueba(id: 'atractivo_a', nombre: 'A'),
        atractivoPrueba(id: 'atractivo_b', nombre: 'B'),
        atractivoPrueba(id: 'atractivo_c', nombre: 'C'),
      ],
    );
    repo = FavoritoRepositoryImpl(entorno.favoritos);
  });

  tearDown(() => entorno.cerrar());

  Future<bool> esFavorito(String id) async => ((await repo.esFavorito(
    usuarioId: 'u1',
    atractivoId: id,
  )) as Exito<bool>).valor;

  test('marcar guarda el favorito y encola crear', () async {
    await repo.marcar(favoritoPrueba(atractivoId: 'atractivo_a'));

    expect(await esFavorito('atractivo_a'), isTrue);
    final cola = (await entorno.filas(TablaCola.tabla)).single;
    expect(cola[TablaCola.entidad], 'favorito');
    expect(cola[TablaCola.entidadId], 'atractivo_a');
    expect(cola[TablaCola.operacion], 'crear');
  });

  test('marcar dos veces es idempotente y no re-encola', () async {
    await repo.marcar(favoritoPrueba(atractivoId: 'atractivo_a'));
    final primera = (await entorno.filas(TablaCola.tabla)).single[TablaCola.id];
    await repo.marcar(favoritoPrueba(atractivoId: 'atractivo_a'));

    expect(await entorno.filas(TablaFavorito.tabla), hasLength(1));
    final cola = await entorno.filas(TablaCola.tabla);
    expect(cola.single[TablaCola.id], primera);
  });

  test('desmarcar borra y encola eliminar sustituyendo el crear', () async {
    await repo.marcar(favoritoPrueba(atractivoId: 'atractivo_a'));
    await repo.desmarcar(
      usuarioId: 'u1',
      atractivoId: 'atractivo_a',
      fechaUtc: kAhoraPrueba.add(const Duration(minutes: 1)),
    );

    expect(await esFavorito('atractivo_a'), isFalse);
    final cola = (await entorno.filas(TablaCola.tabla)).single;
    expect(cola[TablaCola.operacion], 'eliminar');
    final payload = jsonDecode(cola[TablaCola.payload]! as String) as Map;
    expect(payload['fechaUtc'], '2026-11-26T12:01:00.000Z');
  });

  test('marcar tras desmarcar deja una única operación crear', () async {
    final a = favoritoPrueba(atractivoId: 'atractivo_a');
    await repo.marcar(a);
    await repo.desmarcar(
      usuarioId: 'u1',
      atractivoId: 'atractivo_a',
      fechaUtc: kAhoraPrueba,
    );
    await repo.marcar(a);

    final cola = (await entorno.filas(TablaCola.tabla)).single;
    expect(cola[TablaCola.operacion], 'crear');
  });

  test('desmarcar un inexistente es inocuo y no encola', () async {
    final r = await repo.desmarcar(
      usuarioId: 'u1',
      atractivoId: 'atractivo_a',
      fechaUtc: kAhoraPrueba,
    );
    expect(r, isA<Exito<void>>());
    expect(await entorno.filas(TablaCola.tabla), isEmpty);
  });

  test('marcar un atractivo inexistente falla por clave foránea', () async {
    final r = await repo.marcar(favoritoPrueba(atractivoId: 'no_existe'));
    expect((r as Fallo).failure, isA<AlmacenamientoFailure>());
    expect(await entorno.filas(TablaCola.tabla), isEmpty);
  });

  group('listar', () {
    setUp(() async {
      for (final (i, id) in [
        'atractivo_a',
        'atractivo_b',
        'atractivo_c',
      ].indexed) {
        await repo.marcar(
          favoritoPrueba(
            atractivoId: id,
            fecha: kAhoraPrueba.add(Duration(minutes: i)),
          ),
        );
      }
    });

    test('pagina de más reciente a más antiguo', () async {
      final p1 = ((await repo.listar(
        usuarioId: 'u1',
        limite: 2,
      )) as Exito<Pagina<Favorito>>).valor;
      expect(p1.elementos.map((f) => f.atractivoId), [
        'atractivo_c',
        'atractivo_b',
      ]);

      final p2 = ((await repo.listar(
        usuarioId: 'u1',
        limite: 2,
        cursor: p1.cursorSiguiente,
      )) as Exito<Pagina<Favorito>>).valor;
      expect(p2.elementos.map((f) => f.atractivoId), ['atractivo_a']);
      expect(p2.cursorSiguiente, isNull);
    });

    test('no devuelve favoritos de otro usuario', () async {
      final r = ((await repo.listar(
        usuarioId: 'otro',
      )) as Exito<Pagina<Favorito>>).valor;
      expect(r.elementos, isEmpty);
    });
  });

  test('FavoritoModel: ida y vuelta y payload', () {
    final f = favoritoPrueba();
    final vuelta = FavoritoModel.deMap(FavoritoModel.aMap(f));
    expect(vuelta.atractivoId, f.atractivoId);
    expect(vuelta.fechaUtc, f.fechaUtc);
    expect(FavoritoModel.aJson(f), {
      'usuarioId': 'u1',
      'atractivoId': 'atractivo_uno',
      'fechaUtc': '2026-11-26T12:00:00.000Z',
    });
  });
}
