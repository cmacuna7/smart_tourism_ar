// TC-077: paginación por cursor `(fecha, id)` en visitas, favoritos y
// reconocimientos: límites, vacío, último, empates de fecha y cursores
// inválidos. Se ejecuta contra SQLite real (FFI en memoria).
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/data/bd/fechas_sqlite.dart';
import 'package:smart_tourism_ar/core/data/bd/paginacion_sql.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/pagina.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/favoritos/data/models/favorito_model.dart';
import 'package:smart_tourism_ar/features/favoritos/data/repositories/favorito_repository_impl.dart';
import 'package:smart_tourism_ar/features/favoritos/domain/entities/favorito.dart';
import 'package:smart_tourism_ar/features/reconocimiento/data/models/reconocimiento_model.dart';
import 'package:smart_tourism_ar/features/reconocimiento/data/repositories/reconocimiento_repository_impl.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/entities/reconocimiento.dart';
import 'package:smart_tourism_ar/features/visitas/data/models/visita_model.dart';
import 'package:smart_tourism_ar/features/visitas/data/repositories/visita_repository_impl.dart';
import 'package:smart_tourism_ar/features/visitas/domain/entities/visita.dart';

import '../../../fakes/bd_prueba.dart';
import '../../../fakes/datos_prueba.dart';
import '../../../fakes/entorno_bd.dart';
import '../../../fakes/reloj_fijo.dart';

/// Adaptador mínimo para probar las tres paginaciones con las mismas reglas.
class _Listado {
  _Listado({
    required this.nombre,
    required this.sembrar,
    required this.listar,
    required this.idDe,
  });

  final String nombre;

  /// Inserta [n] filas del usuario con las fechas dadas (una por fila).
  final Future<void> Function(
    EntornoBd entorno,
    String usuario,
    List<DateTime> fechas,
  )
  sembrar;
  final Future<Resultado<Pagina<Object>>> Function(
    EntornoBd entorno,
    String usuario,
    String? cursor,
    int limite,
  )
  listar;
  final String Function(Object elemento) idDe;
}

/// Contador global: los ids no se repiten entre siembras del mismo test.
int _contador = 0;

String _n() => (_contador++).toString().padLeft(6, '0');

DateTime _t(int segundos) => kAhoraPrueba.add(Duration(seconds: segundos));

final List<_Listado> _listados = [
  _Listado(
    nombre: 'visitas',
    sembrar: (entorno, usuario, fechas) async {
      final lote = entorno.db.batch();
      for (var i = 0; i < fechas.length; i++) {
        lote.insert(
          TablaVisita.tabla,
          VisitaModel.aMap(
            visitaPrueba(id: 'v${_n()}', usuarioId: usuario, fecha: fechas[i]),
          ),
        );
      }
      await lote.commit(noResult: true);
    },
    listar: (entorno, usuario, cursor, limite) => VisitaRepositoryImpl(
      entorno.visitas,
      RelojFijo(),
    ).listar(usuarioId: usuario, cursor: cursor, limite: limite),
    idDe: (e) => (e as Visita).id,
  ),
  _Listado(
    nombre: 'reconocimientos',
    sembrar: (entorno, usuario, fechas) async {
      final lote = entorno.db.batch();
      for (var i = 0; i < fechas.length; i++) {
        lote.insert(
          TablaReconocimiento.tabla,
          ReconocimientoModel.aMap(
            reconocimientoPrueba(
              id: 'r${_n()}',
              usuarioId: usuario,
              fecha: fechas[i],
            ),
          ),
        );
      }
      await lote.commit(noResult: true);
    },
    listar: (entorno, usuario, cursor, limite) =>
        ReconocimientoRepositoryImpl(entorno.reconocimientos)
            .listar(usuarioId: usuario, cursor: cursor, limite: limite),
    idDe: (e) => (e as Reconocimiento).id,
  ),
];

void main() {
  late EntornoBd entorno;

  setUp(() async {
    entorno = await EntornoBd.crear();
    await sembrarUsuario(entorno.db, id: 'u2');
  });

  tearDown(() => entorno.cerrar());

  for (final listado in _listados) {
    group('paginación de ${listado.nombre}', () {
      Future<Pagina<Object>> pagina(
        String usuario, {
        String? cursor,
        int limite = 20,
      }) async {
        final r = await listado.listar(entorno, usuario, cursor, limite);
        return (r as Exito<Pagina<Object>>).valor;
      }

      Future<List<String>> recorrer(String usuario, int limite) async {
        final ids = <String>[];
        String? cursor;
        var paginas = 0;
        do {
          final p = await pagina(usuario, cursor: cursor, limite: limite);
          ids.addAll(p.elementos.map(listado.idDe));
          cursor = p.cursorSiguiente;
          expect(++paginas, lessThan(1000), reason: 'bucle infinito');
        } while (cursor != null);
        return ids;
      }

      test('sin datos: lista vacía y sin cursor', () async {
        final p = await pagina('u1');

        expect(p.elementos, isEmpty);
        expect(p.cursorSiguiente, isNull);
      });

      test('exactamente `limite` elementos: no hay cursor', () async {
        await listado.sembrar(entorno, 'u1', [
          for (var i = 0; i < 5; i++) _t(i),
        ]);

        final p = await pagina('u1', limite: 5);

        expect(p.elementos, hasLength(5));
        expect(p.cursorSiguiente, isNull);
      });

      test(
        'limite + 1 elementos: página llena y cursor al último visible',
        () async {
          await listado.sembrar(entorno, 'u1', [
            for (var i = 0; i < 6; i++) _t(i),
          ]);

          final p = await pagina('u1', limite: 5);

          expect(p.elementos, hasLength(5));
          expect(p.cursorSiguiente, isNotNull);
          final ultima = await pagina(
            'u1',
            cursor: p.cursorSiguiente,
            limite: 5,
          );
          expect(ultima.elementos, hasLength(1));
          expect(ultima.cursorSiguiente, isNull);
        },
      );

      test(
        'orden descendente por fecha y recorrido completo sin repetir',
        () async {
          await listado.sembrar(entorno, 'u1', [
            for (var i = 0; i < 120; i++) _t(i),
          ]);

          final ids = await recorrer('u1', 50);

          expect(ids, hasLength(120));
          expect(ids.toSet(), hasLength(120));
          // La fecha crece con el índice, así que el orden esperado es inverso.
          expect(ids, ids.toList()..sort((a, b) => b.compareTo(a)));
        },
      );

      test(
        'fechas idénticas: el id desempata y no se pierde ni repite nada',
        () async {
          await listado.sembrar(entorno, 'u1', [
            for (var i = 0; i < 23; i++) _t(0),
          ]);

          final ids = await recorrer('u1', 5);

          expect(ids, hasLength(23));
          expect(ids.toSet(), hasLength(23));
          expect(ids, ids.toList()..sort((a, b) => b.compareTo(a)));
        },
      );

      test('el límite se acota a 1..50', () async {
        await listado.sembrar(entorno, 'u1', [
          for (var i = 0; i < 60; i++) _t(i),
        ]);

        expect((await pagina('u1', limite: 0)).elementos, hasLength(1));
        expect((await pagina('u1', limite: -7)).elementos, hasLength(1));
        expect((await pagina('u1', limite: 1)).elementos, hasLength(1));
        expect((await pagina('u1', limite: 50)).elementos, hasLength(50));
        expect((await pagina('u1', limite: 51)).elementos, hasLength(50));
        expect((await pagina('u1', limite: 100000)).elementos, hasLength(50));
      });

      test(
        'una fila nueva más reciente no altera las páginas siguientes',
        () async {
          await listado.sembrar(entorno, 'u1', [
            for (var i = 0; i < 10; i++) _t(i),
          ]);
          final primera = await pagina('u1', limite: 4);

          await listado.sembrar(entorno, 'u1', [_t(500)]);
          final segunda = await pagina(
            'u1',
            cursor: primera.cursorSiguiente,
            limite: 4,
          );

          final idsPrimera = primera.elementos.map(listado.idDe).toSet();
          final idsSegunda = segunda.elementos.map(listado.idDe).toSet();
          expect(idsPrimera.intersection(idsSegunda), isEmpty);
          expect(idsSegunda, hasLength(4));
        },
      );

      test(
        'un cursor al final de los datos devuelve una página vacía',
        () async {
          await listado.sembrar(entorno, 'u1', [
            for (var i = 0; i < 3; i++) _t(i),
          ]);
          final todo = await pagina('u1', limite: 3);
          final cursorFinal = codificarCursor(
            fechaASql(_t(0)),
            todo.elementos
                .map(listado.idDe)
                .reduce((a, b) => a.compareTo(b) < 0 ? a : b),
          );

          final p = await pagina('u1', cursor: cursorFinal);

          expect(p.elementos, isEmpty);
          expect(p.cursorSiguiente, isNull);
        },
      );

      test(
        'un cursor bien formado de una fila inexistente sigue siendo válido',
        () async {
          await listado.sembrar(entorno, 'u1', [
            for (var i = 0; i < 4; i++) _t(i),
          ]);

          final p = await pagina(
            'u1',
            cursor: codificarCursor(fechaASql(_t(2)), 'zzz'),
          );

          // Todo lo anterior a (t2, 'zzz') en orden descendente: t2 con id < zzz y t0..t1.
          expect(p.elementos, hasLength(3));
        },
      );

      test('cursores mal formados devuelven DatosInvalidos', () async {
        for (final cursor in ['', '|', 'sin-separador', '|id', 'fecha|']) {
          final r = await listado.listar(entorno, 'u1', cursor, 20);
          expect(
            (r as Fallo).failure,
            isA<DatosInvalidosFailure>(),
            reason: "'$cursor'",
          );
        }
      });

      test('un cursor de otro usuario no filtra datos ajenos', () async {
        await listado.sembrar(entorno, 'u1', [
          for (var i = 0; i < 3; i++) _t(i),
        ]);
        await listado.sembrar(entorno, 'u2', [
          for (var i = 100; i < 105; i++) _t(i),
        ]);

        final u1 = await recorrer('u1', 2);
        final u2 = await recorrer('u2', 2);

        expect(u1, hasLength(3));
        expect(u2, hasLength(5));
      });

      test(
        'un cursor con SQL inyectado se trata como texto (parámetros)',
        () async {
          await listado.sembrar(entorno, 'u1', [
            for (var i = 0; i < 3; i++) _t(i),
          ]);
          await listado.sembrar(entorno, 'u2', [_t(9)]);

          final r = await listado.listar(entorno, 'u1', "x' OR '1'='1|y", 20);

          // 'x...' ordena después de cualquier fecha ISO: salen las 3 de u1, nunca
          // las de otro usuario.
          final elementos = (r as Exito<Pagina<Object>>).valor.elementos;
          expect(elementos, hasLength(3));
        },
      );
    });
  }

  group('paginación de favoritos (cursor por atractivo_id)', () {
    late FavoritoRepositoryImpl repo;

    setUp(() async {
      repo = FavoritoRepositoryImpl(entorno.favoritos);
      await entorno.atractivos.aplicarLote([
        for (var i = 0; i < 30; i++)
          atractivoPrueba(id: 'atractivo_${i.toString().padLeft(2, '0')}'),
      ], sincronizadoUtc: kAhoraPrueba);
    });

    Future<void> sembrar(String usuario, List<DateTime> fechas) async {
      final lote = entorno.db.batch();
      for (var i = 0; i < fechas.length; i++) {
        lote.insert(
          TablaFavorito.tabla,
          FavoritoModel.aMap(
            favoritoPrueba(
              usuarioId: usuario,
              atractivoId: 'atractivo_${i.toString().padLeft(2, '0')}',
              fecha: fechas[i],
            ),
          ),
        );
      }
      await lote.commit(noResult: true);
    }

    Future<Pagina<Favorito>> pagina(String? cursor, int limite) async =>
        ((await repo.listar(
          usuarioId: 'u1',
          cursor: cursor,
          limite: limite,
        )) as Exito<Pagina<Favorito>>).valor;

    test(
      'vacío, exacto, límite+1 y recorrido completo con empates de fecha',
      () async {
        expect((await pagina(null, 5)).elementos, isEmpty);

        await sembrar('u1', [for (var i = 0; i < 25; i++) _t(i % 3)]);

        final vistos = <String>[];
        String? cursor;
        var paginas = 0;
        do {
          final p = await pagina(cursor, 10);
          vistos.addAll(p.elementos.map((f) => f.atractivoId));
          cursor = p.cursorSiguiente;
          paginas++;
        } while (cursor != null);

        expect(paginas, 3);
        expect(vistos, hasLength(25));
        expect(vistos.toSet(), hasLength(25));
      },
    );

    test('limites 0, negativo y 500 se acotan', () async {
      await sembrar('u1', [for (var i = 0; i < 30; i++) _t(i)]);

      expect((await pagina(null, 0)).elementos, hasLength(1));
      expect((await pagina(null, -1)).elementos, hasLength(1));
      expect((await pagina(null, 500)).elementos, hasLength(30));
    });

    test('cursor mal formado devuelve DatosInvalidos', () async {
      final r = await repo.listar(usuarioId: 'u1', cursor: 'roto');

      expect((r as Fallo).failure, isA<DatosInvalidosFailure>());
    });
  });
}
