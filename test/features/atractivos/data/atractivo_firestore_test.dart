// Fuente remota del catálogo sobre Firestore (fake_cloud_firestore): cursor
// compuesto (N4), omisión de documentos inválidos (N5), fechas UTC y escritura
// con control optimista. Las reglas de seguridad se prueban con el emulador.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/core/logging/registro.dart';
import 'package:smart_tourism_ar/features/atractivos/data/datasources/remote/atractivo_firestore_datasource.dart';
import 'package:smart_tourism_ar/features/atractivos/data/datasources/remote/atractivo_remote_datasource.dart';
import 'package:smart_tourism_ar/features/atractivos/data/models/atractivo_firestore_model.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';

import '../../../fakes/datos_prueba.dart';

class _FirestoreMock extends Mock implements FirebaseFirestore {}

final DateTime _t0 = DateTime.utc(2026, 11, 26, 10);

Map<String, Object?> _doc({
  DateTime? fecha,
  int version = 1,
  Map<String, Object?> extra = const {},
  List<String> sin = const [],
}) {
  final base = <String, Object?>{
    'nombre': 'Basílica',
    'descripcionHistorica': 'Historia',
    'descripcionCultural': 'Cultura',
    'categoria': 'sitio_historico',
    'latitud': -0.215,
    'longitud': -78.5075,
    'imagenes': [
      {'orden': 0, 'rutaAsset': 'assets/imagenes/atractivos/a.jpg'},
    ],
    'textoNarracion': 'Texto',
    'idioma': 'es',
    'activo': true,
    'version': version,
    'fechaActualizacionUtc': Timestamp.fromDate(fecha ?? _t0),
    'actualizadoPor': 'admin1',
    ...extra,
  };
  sin.forEach(base.remove);
  return base;
}

void main() {
  late FakeFirebaseFirestore firestore;
  late String? uid;
  late AtractivoFirestoreDataSource remoto;
  late List<String> logs;
  late void Function(String, {required int nivel, String nombre}) sumidero;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    uid = 'admin1';
    remoto = AtractivoFirestoreDataSource(firestore, () => uid);
    logs = [];
    sumidero = Registro.sumidero;
    Registro.sumidero = (m, {required nivel, nombre = ''}) => logs.add(m);
  });
  tearDown(() => Registro.sumidero = sumidero);

  Future<void> sembrar(String id, Map<String, Object?> datos) =>
      firestore.collection('atractivos').doc(id).set(datos);

  Future<List<AtractivoTuristico>> lote({
    DateTime? desde,
    CursorCatalogo? despuesDe,
    int limite = 100,
  }) async {
    final r = await remoto.obtenerLote(
      desdeUtc: desde,
      despuesDe: despuesDe,
      limite: limite,
    );
    return (r as Exito<List<AtractivoTuristico>>).valor;
  }

  group('lectura incremental', () {
    test('ordena por (fechaActualizacionUtc, id) y devuelve UTC', () async {
      await sembrar(
        'b_atractivo',
        _doc(fecha: _t0.add(const Duration(hours: 1))),
      );
      await sembrar('c_atractivo', _doc(fecha: _t0));
      await sembrar('a_atractivo', _doc(fecha: _t0));

      final r = await lote();

      expect(r.map((a) => a.id), ['a_atractivo', 'c_atractivo', 'b_atractivo']);
      expect(r.every((a) => a.fechaActualizacionUtc.isUtc), isTrue);
      expect(r.first.fechaActualizacionUtc, _t0);
    });

    test('desdeUtc incluye el instante exacto (>=)', () async {
      await sembrar(
        'viejo_uno',
        _doc(fecha: _t0.subtract(const Duration(seconds: 1))),
      );
      await sembrar('justo_uno', _doc(fecha: _t0));
      await sembrar(
        'nuevo_uno',
        _doc(fecha: _t0.add(const Duration(seconds: 1))),
      );

      final r = await lote(desde: _t0);

      expect(r.map((a) => a.id), ['justo_uno', 'nuevo_uno']);
    });

    test(
      'N4: el cursor compuesto no pierde documentos con la misma fecha',
      () async {
        for (final id in ['doc_a', 'doc_b', 'doc_c', 'doc_d', 'doc_e']) {
          await sembrar(id, _doc());
        }

        final primero = await lote(limite: 2);
        final segundo = await lote(
          limite: 2,
          despuesDe: (fechaUtc: _t0, id: primero.last.id),
        );
        final tercero = await lote(
          limite: 2,
          despuesDe: (fechaUtc: _t0, id: segundo.last.id),
        );

        expect(primero.map((a) => a.id), ['doc_a', 'doc_b']);
        expect(segundo.map((a) => a.id), ['doc_c', 'doc_d']);
        expect(tercero.map((a) => a.id), ['doc_e']);
      },
    );

    test('el cursor continúa en una fecha posterior con ids menores', () async {
      await sembrar('zeta_uno', _doc());
      await sembrar(
        'alfa_uno',
        _doc(fecha: _t0.add(const Duration(minutes: 1))),
      );

      final r = await lote(despuesDe: (fechaUtc: _t0, id: 'zeta_uno'));

      expect(r.map((a) => a.id), ['alfa_uno']);
    });

    test('incluye los documentos inactivos (baja lógica)', () async {
      await sembrar('baja_uno', _doc(extra: {'activo': false}));

      final r = await lote();

      expect(r.single.activo, isFalse);
    });
  });

  group('N5: documentos inválidos', () {
    final invalidos = <String, Map<String, Object?>>{
      'sin nombre': _doc(sin: ['nombre']),
      'nombre vacío': _doc(extra: {'nombre': ''}),
      'categoría desconocida': _doc(extra: {'categoria': 'parque'}),
      'latitud fuera de rango': _doc(extra: {'latitud': 123.0}),
      'tipo de latitud incorrecto': _doc(extra: {'latitud': 'x'}),
      'imagen con http': _doc(
        extra: {
          'imagenes': [
            {'orden': 0, 'url': 'http://ejemplo.org/a.jpg'},
          ],
        },
      ),
      'imagen sin origen': _doc(
        extra: {
          'imagenes': [
            {'orden': 0},
          ],
        },
      ),
      'versión 0': _doc(version: 0),
      'idioma no admitido': _doc(extra: {'idioma': 'en'}),
      'contenido AR con 6 datos': _doc(
        extra: {
          'contenidoAr': {
            'titulo': 'T',
            'datosClave': ['1', '2', '3', '4', '5', '6'],
          },
        },
      ),
    };

    // fake_cloud_firestore no ordena tipos mezclados como el servidor real,
    // así que la fecha que no es Timestamp se prueba sobre el modelo.
    test('el modelo rechaza una fecha que no es Timestamp', () {
      final datos = _doc(extra: {'fechaActualizacionUtc': '2026'});

      expect(
        () => AtractivoFirestoreModel.deDocumento('malo_uno', datos),
        throwsA(isA<FormatException>()),
      );
    });

    for (final entrada in invalidos.entries) {
      test('omite "${entrada.key}" sin abortar el lote', () async {
        await sembrar('bueno_uno', _doc());
        await sembrar('malo_uno', entrada.value);

        final r = await lote();

        expect(r.map((a) => a.id), ['bueno_uno']);
      });
    }

    test('un id que no es slug se omite', () async {
      await sembrar('Id-Malo', _doc());
      await sembrar('bueno_uno', _doc());

      expect((await lote()).map((a) => a.id), ['bueno_uno']);
    });

    test(
      'completa el lote con válidos aunque haya inválidos en medio',
      () async {
        await sembrar('a_malo', _doc(extra: {'nombre': ''}));
        await sembrar('b_bueno', _doc());
        await sembrar('c_bueno', _doc());
        await sembrar('d_bueno', _doc());

        final r = await lote(limite: 2);

        expect(r.map((a) => a.id), ['b_bueno', 'c_bueno']);
      },
    );

    test('el log del documento omitido no contiene sus datos', () async {
      await sembrar(
        'malo_uno',
        _doc(extra: {'nombre': '', 'direccion': 'Calle Secreta 123'}),
      );

      await lote();

      expect(logs, isNotEmpty);
      expect(logs.join(), isNot(contains('Calle Secreta')));
      expect(logs.join(), contains('malo_uno'));
    });
  });

  group('fallos remotos', () {
    test('una excepción de Firestore se traduce a Failure', () async {
      final mock = _FirestoreMock();
      when(() => mock.collection(any())).thenThrow(
        FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'),
      );

      final r = await AtractivoFirestoreDataSource(
        mock,
        () => uid,
      ).obtenerLote();

      expect(
        (r as Fallo<List<AtractivoTuristico>>).failure,
        isA<SinConexionFailure>(),
      );
    });
  });

  group('modelo', () {
    test('rechaza una fecha de actualización que no es Timestamp', () {
      expect(
        () => AtractivoFirestoreModel.deDocumento(
          'a_uno',
          _doc(extra: {'fechaActualizacionUtc': DateTime.utc(2026)}),
        ),
        throwsFormatException,
      );
    });

    test('ida y vuelta conserva el contenido', () {
      final original = atractivoPrueba(id: 'ida_vuelta', version: 3);

      final doc = AtractivoFirestoreModel.aDocumento(
        original,
        version: 3,
        actualizadoPor: 'admin1',
      )..['fechaActualizacionUtc'] = Timestamp.fromDate(_t0);
      final copia = AtractivoFirestoreModel.deDocumento('ida_vuelta', doc);

      expect(copia.nombre, original.nombre);
      expect(copia.version, 3);
      expect(copia.categoria, original.categoria);
      expect(copia.imagenes.length, original.imagenes.length);
      expect(doc.containsKey('direccion'), original.direccion != null);
    });

    test('el mensaje de la excepción no incluye valores del documento', () {
      try {
        AtractivoFirestoreModel.deDocumento(
          'a_uno',
          _doc(extra: {'nombre': '', 'descripcionCultural': 'SECRETO'}),
        );
        fail('debía lanzar');
      } on FormatException catch (e) {
        expect(e.message, isNot(contains('SECRETO')));
      }
    });
  });

  group('escritura de administrador (control optimista)', () {
    Future<Map<String, dynamic>?> leer(String id) async =>
        (await firestore.collection('atractivos').doc(id).get()).data();

    test('crea un documento nuevo con version 1 y actualizadoPor', () async {
      final r = await remoto.guardar(atractivoPrueba(id: 'nuevo_uno'));

      expect((r as Exito<AtractivoTuristico>).valor.version, 1);
      final datos = (await leer('nuevo_uno'))!;
      expect(datos['actualizadoPor'], 'admin1');
      expect(datos['version'], 1);
      expect(datos['fechaActualizacionUtc'], isA<Timestamp>());
    });

    test('actualiza con la versión conocida y avanza a version + 1', () async {
      await sembrar('edit_uno', _doc());

      final r = await remoto.guardar(atractivoPrueba(id: 'edit_uno'));

      expect((r as Exito<AtractivoTuristico>).valor.version, 2);
    });

    test(
      'ConflictoFailure si la versión del cliente está desactualizada',
      () async {
        await sembrar('edit_uno', _doc(version: 4));

        final r = await remoto.guardar(
          atractivoPrueba(id: 'edit_uno', version: 3),
        );

        expect(
          (r as Fallo<AtractivoTuristico>).failure,
          isA<ConflictoFailure>(),
        );
        expect((await leer('edit_uno'))!['version'], 4);
      },
    );

    test('ConflictoFailure si se crea con una versión distinta de 1', () async {
      final r = await remoto.guardar(
        atractivoPrueba(id: 'nuevo_dos', version: 2),
      );

      expect((r as Fallo<AtractivoTuristico>).failure, isA<ConflictoFailure>());
      expect(await leer('nuevo_dos'), isNull);
    });

    test('sin usuario autenticado es NoAutorizado', () async {
      uid = null;

      final r = await remoto.guardar(atractivoPrueba(id: 'nuevo_uno'));

      expect(
        (r as Fallo<AtractivoTuristico>).failure,
        isA<NoAutorizadoFailure>(),
      );
    });

    test('desactivar hace la baja lógica con version + 1', () async {
      await sembrar('baja_uno', _doc());

      final r = await remoto.desactivar(id: 'baja_uno', versionEsperada: 1);

      final a = (r as Exito<AtractivoTuristico>).valor;
      expect(a.activo, isFalse);
      expect(a.version, 2);
    });

    test('desactivar: NoEncontrado y Conflicto', () async {
      final noExiste = await remoto.desactivar(
        id: 'fantasma',
        versionEsperada: 1,
      );
      expect(
        (noExiste as Fallo<AtractivoTuristico>).failure,
        isA<NoEncontradoFailure>(),
      );

      await sembrar('baja_uno', _doc(version: 3));
      final conflicto = await remoto.desactivar(
        id: 'baja_uno',
        versionEsperada: 1,
      );
      expect(
        (conflicto as Fallo<AtractivoTuristico>).failure,
        isA<ConflictoFailure>(),
      );
    });
  });

  group('H8: ancla modificada entre dos lotes', () {
    test('si el ancla cambió de fecha no se pierden los documentos con la '
        'fecha del cursor', () async {
      await sembrar('a_atractivo', _doc(fecha: _t0));
      await sembrar('b_atractivo', _doc(fecha: _t0));
      await sembrar('c_atractivo', _doc(fecha: _t0));
      final primero = await lote(limite: 1);
      expect(primero.single.id, 'a_atractivo');
      final cursor = (fechaUtc: _t0, id: 'a_atractivo');

      await sembrar(
        'a_atractivo',
        _doc(fecha: _t0.add(const Duration(hours: 1)), version: 2),
      );
      final segundo = await lote(despuesDe: cursor);

      expect(
        segundo.map((a) => a.id),
        containsAll(['b_atractivo', 'c_atractivo']),
      );
    });

    test('con el ancla intacta continúa tras ella sin repetirla', () async {
      await sembrar('a_atractivo', _doc(fecha: _t0));
      await sembrar('b_atractivo', _doc(fecha: _t0));

      final r = await lote(despuesDe: (fechaUtc: _t0, id: 'a_atractivo'));

      expect(r.map((a) => a.id), ['b_atractivo']);
    });
  });
}
