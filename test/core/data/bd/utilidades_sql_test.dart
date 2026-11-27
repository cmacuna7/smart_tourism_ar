import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/data/bd/conversiones_sql.dart';
import 'package:smart_tourism_ar/core/data/bd/ejecucion_local.dart';
import 'package:smart_tourism_ar/core/data/bd/fechas_sqlite.dart';
import 'package:smart_tourism_ar/core/data/bd/paginacion_sql.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';
import 'package:smart_tourism_ar/features/rutas/domain/entities/ruta.dart';

import '../../../fakes/bd_prueba.dart';

void main() {
  group('fechas', () {
    test('formato de longitud fija con milisegundos y Z', () {
      expect(fechaASql(DateTime.utc(2026, 1, 2)), '2026-01-02T00:00:00.000Z');
      expect(
        fechaASql(DateTime.utc(2026, 1, 2, 3, 4, 5, 6, 789)),
        '2026-01-02T03:04:05.006Z',
      );
    });

    test('el orden lexicográfico es cronológico', () {
      final a = fechaASql(DateTime.utc(2026, 1, 2, 3, 4, 5, 9));
      final b = fechaASql(DateTime.utc(2026, 1, 2, 3, 4, 5, 10));
      expect(a.compareTo(b), lessThan(0));
    });

    test('ida y vuelta conserva el instante en UTC', () {
      final fecha = DateTime.utc(2026, 11, 26, 12, 30, 15, 250);
      final vuelta = fechaDeSql(fechaASql(fecha));
      expect(vuelta, fecha);
      expect(vuelta.isUtc, isTrue);
    });

    test('rechaza fechas locales y textos sin zona UTC', () {
      expect(() => fechaASql(DateTime(2026)), throwsArgumentError);
      expect(
        () => fechaDeSql('2026-01-02T03:04:05.000'),
        throwsFormatException,
      );
      expect(() => fechaDeSql('no es fecha'), throwsFormatException);
    });
  });

  group('enums', () {
    test('convierte a snake_case y viceversa', () {
      expect(enumASql(CategoriaAtractivo.sitioHistorico), 'sitio_historico');
      expect(enumASql(PerfilRuta.aPie), 'a_pie');
      expect(enumASql(PerfilRuta.enCoche), 'en_coche');
      expect(
        enumDeSql(CategoriaAtractivo.values, 'sitio_historico'),
        CategoriaAtractivo.sitioHistorico,
      );
    });

    test('un valor desconocido lanza FormatException', () {
      expect(
        () => enumDeSql(PerfilRuta.values, 'en_bici'),
        throwsFormatException,
      );
    });
  });

  group('FilaSql', () {
    final fila = <String, Object?>{
      't': 'x',
      'n': 3,
      'r': 2,
      'b': 1,
      'o': null,
      'f': '2026-01-02T00:00:00.000Z',
    };

    test('lee columnas con su tipo', () {
      expect(fila.texto('t'), 'x');
      expect(fila.entero('n'), 3);
      expect(fila.real('r'), 2.0);
      expect(fila.booleano('b'), isTrue);
      expect(fila.textoOpcional('o'), isNull);
      expect(fila.fecha('f'), DateTime.utc(2026, 1, 2));
    });

    test('falla si falta la columna o el tipo no coincide', () {
      expect(() => fila.texto('n'), throwsFormatException);
      expect(() => fila.entero('ausente'), throwsFormatException);
      expect(() => fila.textoOpcional('n'), throwsFormatException);
    });
  });

  group('paginación', () {
    test('el cursor hace ida y vuelta', () {
      final cursor = codificarCursor('2026-01-02T00:00:00.000Z', 'id-1');
      final posicion = decodificarCursor(cursor);
      expect(posicion.fecha, '2026-01-02T00:00:00.000Z');
      expect(posicion.id, 'id-1');
    });

    test('un cursor mal formado lanza FormatException', () {
      expect(() => decodificarCursor('sin-separador'), throwsFormatException);
      expect(() => decodificarCursor('|id'), throwsFormatException);
      expect(() => decodificarCursor('fecha|'), throwsFormatException);
    });

    test('normaliza el límite entre 1 y el máximo', () {
      expect(normalizarLimite(0), 1);
      expect(normalizarLimite(20), 20);
      expect(normalizarLimite(500), kLimiteMaximoPagina);
    });

    test('armarPagina recorta el elemento extra y fija el cursor', () {
      final pagina = armarPagina<int>([1, 2, 3], 2, (e) => 'c$e');
      expect(pagina.elementos, [1, 2]);
      expect(pagina.cursorSiguiente, 'c2');
    });

    test('armarPagina sin elemento extra no devuelve cursor', () {
      final pagina = armarPagina<int>([1, 2], 2, (e) => 'c$e');
      expect(pagina.elementos, [1, 2]);
      expect(pagina.cursorSiguiente, isNull);
    });

    test('la condición de cursor usa tres parámetros', () {
      final condicion = condicionDespuesDeCursor('f', 'i');
      expect('?'.allMatches(condicion), hasLength(3));
      expect(argumentosCursor((fecha: 'F', id: 'I')), ['F', 'F', 'I']);
    });
  });

  group('ejecutarLocal', () {
    test('devuelve Exito con el valor', () async {
      final r = await ejecutarLocal(() async => 5);
      expect((r as Exito<int>).valor, 5);
    });

    test('traduce DatabaseException a AlmacenamientoFailure', () async {
      final db = await abrirBdPrueba();
      addTearDown(db.close);
      final r = await ejecutarLocal(() => db.rawQuery('SELECT * FROM nada'));
      expect(r, isA<Fallo<List<Map<String, Object?>>>>());
      expect(
        (r as Fallo<List<Map<String, Object?>>>).failure,
        isA<AlmacenamientoFailure>(),
      );
    });

    test('traduce errores de formato y de aserción a DatosInvalidos', () async {
      final formato = await ejecutarLocal<int>(
        () async => throw const FormatException('x'),
      );
      final tipo = await ejecutarLocal<int>(() async => throw TypeError());
      final aserto = await ejecutarLocal<int>(
        () async => throw AssertionError('x'),
      );
      for (final r in [formato, tipo, aserto]) {
        expect((r as Fallo<int>).failure, isA<DatosInvalidosFailure>());
      }
    });

    test('filasAfectadas cuenta las filas de la última escritura', () async {
      final db = await abrirBdPrueba();
      addTearDown(db.close);
      await sembrarUsuario(db);
      await db.update('usuario', {'nombre': 'Luis'});
      expect(await filasAfectadas(db), 1);
    });
  });
}
