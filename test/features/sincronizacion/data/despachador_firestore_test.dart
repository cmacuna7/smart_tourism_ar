// Escritores remotos sobre Firestore (fake_cloud_firestore): idempotencia de
// visitas y reconocimientos, "gana la última escritura" de favoritos y mapeo de
// errores recuperables/no recuperables. Las reglas se prueban con el emulador.
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_tourism_ar/core/data/cola/entrada_cola_model.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/tipo_entidad_sync.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/favoritos/data/datasources/remote/favorito_firestore_datasource.dart';
import 'package:smart_tourism_ar/features/favoritos/data/models/favorito_model.dart';
import 'package:smart_tourism_ar/features/favoritos/domain/entities/favorito.dart';
import 'package:smart_tourism_ar/features/reconocimiento/data/datasources/remote/reconocimiento_firestore_datasource.dart';
import 'package:smart_tourism_ar/features/reconocimiento/data/models/reconocimiento_model.dart';
import 'package:smart_tourism_ar/features/sincronizacion/data/datasources/remote/despachador_firestore.dart';
import 'package:smart_tourism_ar/features/sincronizacion/data/politica_reintentos.dart';
import 'package:smart_tourism_ar/features/visitas/data/datasources/remote/visita_firestore_datasource.dart';
import 'package:smart_tourism_ar/features/visitas/data/models/visita_model.dart';

import '../../../fakes/datos_prueba.dart';

class _FirestoreMock extends Mock implements FirebaseFirestore {}

EntradaColaModel _entrada({
  required TipoEntidadSync entidad,
  required String id,
  required Map<String, Object?> payload,
  OperacionSync operacion = OperacionSync.crear,
  String usuarioId = 'u1',
}) => EntradaColaModel(
  id: 1,
  usuarioId: usuarioId,
  entidad: entidad,
  entidadId: id,
  operacion: operacion,
  payload: jsonEncode(payload),
  proximoIntentoUtc: kAhoraPrueba,
  fechaCreacionUtc: kAhoraPrueba,
);

void main() {
  late FakeFirebaseFirestore firestore;
  late List<Favorito> alineados;
  late DespachadorFirestore despachador;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    alineados = [];
    despachador = DespachadorFirestore({
      TipoEntidadSync.visita: VisitaFirestoreDataSource(firestore),
      TipoEntidadSync.favorito: FavoritoFirestoreDataSource(
        firestore,
        (f, _) async => alineados.add(f),
      ),
      TipoEntidadSync.reconocimiento: ReconocimientoFirestoreDataSource(
        firestore,
      ),
    });
  });

  DocumentReference<Map<String, dynamic>> ref(String coleccion, String id) =>
      firestore.doc('usuarios/u1/$coleccion/$id');

  group('visita', () {
    EntradaColaModel visita({String id = 'v1', String usuarioId = 'u1'}) =>
        _entrada(
          entidad: TipoEntidadSync.visita,
          id: id,
          usuarioId: usuarioId,
          payload: VisitaModel.aJson(visitaPrueba(id: id)),
        );

    test('crea el documento con id del cliente y fecha Timestamp', () async {
      final r = await despachador.enviar(visita());

      expect(r, isA<Exito<void>>());
      final datos = (await ref('visitas', 'v1').get()).data()!;
      expect(datos['atractivoId'], 'atractivo_uno');
      expect(datos['fechaUtc'], isA<Timestamp>());
      expect(datos['origen'], 'manual');
    });

    test('un reintento es idempotente: un solo documento', () async {
      await despachador.enviar(visita());
      final antes = (await ref('visitas', 'v1').get()).data();

      final r = await despachador.enviar(visita());

      expect(r, isA<Exito<void>>());
      expect((await ref('visitas', 'v1').get()).data(), antes);
      expect((await firestore.collection('usuarios/u1/visitas').get()).size, 1);
    });

    test('eliminar un documento inexistente no falla', () async {
      final r = await despachador.enviar(
        _entrada(
          entidad: TipoEntidadSync.visita,
          id: 'no_existe',
          operacion: OperacionSync.eliminar,
          payload: const {},
        ),
      );

      expect(r, isA<Exito<void>>());
    });

    test('payload de otro usuario: DatosInvalidos (no recuperable)', () async {
      final r = await despachador.enviar(
        _entrada(
          entidad: TipoEntidadSync.visita,
          id: 'v1',
          payload: VisitaModel.aJson(visitaPrueba(usuarioId: 'u2')),
        ),
      );

      expect((r as Fallo<void>).failure, isA<DatosInvalidosFailure>());
      expect((await ref('visitas', 'v1').get()).exists, isFalse);
    });

    test('payload que no es JSON: DatosInvalidos', () async {
      final entrada = EntradaColaModel(
        usuarioId: 'u1',
        entidad: TipoEntidadSync.visita,
        entidadId: 'v1',
        operacion: OperacionSync.crear,
        payload: 'no es json',
        proximoIntentoUtc: kAhoraPrueba,
        fechaCreacionUtc: kAhoraPrueba,
      );

      final r = await despachador.enviar(entrada);

      expect((r as Fallo<void>).failure, isA<DatosInvalidosFailure>());
    });
  });

  group('reconocimiento', () {
    test('crea y repite sin duplicar', () async {
      final entrada = _entrada(
        entidad: TipoEntidadSync.reconocimiento,
        id: 'r1',
        payload: ReconocimientoModel.aJson(reconocimientoPrueba()),
      );

      await despachador.enviar(entrada);
      final r = await despachador.enviar(entrada);

      expect(r, isA<Exito<void>>());
      final datos = (await ref('reconocimientos', 'r1').get()).data()!;
      expect(datos['confianza'], 0.93);
      expect(datos['fechaUtc'], isA<Timestamp>());
    });
  });

  group('favorito: gana la última escritura', () {
    final t0 = kAhoraPrueba;

    EntradaColaModel entrada(OperacionSync op, DateTime fecha) => _entrada(
      entidad: TipoEntidadSync.favorito,
      id: 'atractivo_uno',
      operacion: op,
      payload: FavoritoModel.aJson(favoritoPrueba(fecha: fecha)),
    );

    Future<void> remoto(DateTime fecha) => ref(
      'favoritos',
      'atractivo_uno',
    ).set(FavoritoModel.aDocumento(favoritoPrueba(fecha: fecha)));

    test('crear escribe el documento', () async {
      final r = await despachador.enviar(entrada(OperacionSync.crear, t0));

      expect(r, isA<Exito<void>>());
      final datos = (await ref('favoritos', 'atractivo_uno').get()).data()!;
      expect(datos['fechaUtc'], Timestamp.fromDate(t0));
    });

    test(
      'crear con una fecha posterior reemplaza al documento existente '
      '(corrección de expectativa H1: antes conservaba la fecha vieja)',
      () async {
        await remoto(t0);
        final nueva = t0.add(const Duration(hours: 1));

        final r = await despachador.enviar(entrada(OperacionSync.crear, nueva));

        expect(r, isA<Exito<void>>());
        final datos = (await ref('favoritos', 'atractivo_uno').get()).data()!;
        expect(datos['fechaUtc'], Timestamp.fromDate(nueva));
      },
    );

    test(
      'crear con la misma fecha o una anterior no modifica el documento',
      () async {
        final remota = t0.add(const Duration(hours: 1));
        await remoto(remota);

        for (final fecha in [remota, t0]) {
          final r = await despachador.enviar(
            entrada(OperacionSync.crear, fecha),
          );
          expect(r, isA<Exito<void>>());
        }

        final datos = (await ref('favoritos', 'atractivo_uno').get()).data()!;
        expect(datos['fechaUtc'], Timestamp.fromDate(remota));
      },
    );

    test('eliminar borra si la baja es posterior o igual', () async {
      await remoto(t0);

      final r = await despachador.enviar(entrada(OperacionSync.eliminar, t0));

      expect(r, isA<Exito<void>>());
      expect((await ref('favoritos', 'atractivo_uno').get()).exists, isFalse);
      expect(alineados, isEmpty);
    });

    test('eliminar con un favorito remoto más nuevo: la baja pierde', () async {
      final nuevo = t0.add(const Duration(minutes: 5));
      await remoto(nuevo);

      final r = await despachador.enviar(entrada(OperacionSync.eliminar, t0));

      expect(r, isA<Exito<void>>());
      expect((await ref('favoritos', 'atractivo_uno').get()).exists, isTrue);
      expect(alineados.single.fechaUtc, nuevo);
    });

    test('eliminar sin documento remoto es un no-op idempotente', () async {
      final r = await despachador.enviar(entrada(OperacionSync.eliminar, t0));

      expect(r, isA<Exito<void>>());
      expect(alineados, isEmpty);
    });

    test('si alinear lo local falla, devuelve un fallo recuperable y avisa '
        '(corrección de expectativa H2: antes silenciaba el fallo)', () async {
      final fallido = FavoritoFirestoreDataSource(
        firestore,
        (_, _) async => throw StateError('bd cerrada'),
      );
      await remoto(t0.add(const Duration(hours: 1)));

      final r = await fallido.enviar(entrada(OperacionSync.eliminar, t0));

      final failure = (r as Fallo<void>).failure;
      expect(failure, isA<DesconocidoFailure>());
      expect(PoliticaReintentos().esRecuperable(failure), isTrue);
    });

    test('alinear recibe el id de la entrada que originó la baja', () async {
      final ids = <int>[];
      final conId = FavoritoFirestoreDataSource(
        firestore,
        (_, id) async => ids.add(id),
      );
      await remoto(t0.add(const Duration(hours: 1)));

      await conId.enviar(entrada(OperacionSync.eliminar, t0));

      expect(ids, [1]);
    });

    test('payload con otro atractivo: DatosInvalidos', () async {
      final mala = _entrada(
        entidad: TipoEntidadSync.favorito,
        id: 'otro_atractivo',
        payload: FavoritoModel.aJson(favoritoPrueba()),
      );

      final r = await despachador.enviar(mala);

      expect((r as Fallo<void>).failure, isA<DatosInvalidosFailure>());
    });
  });

  group('errores de Firestore', () {
    test('entidad sin escritor registrado: DatosInvalidos', () async {
      const vacio = DespachadorFirestore({});

      final r = await vacio.enviar(
        _entrada(
          entidad: TipoEntidadSync.visita,
          id: 'v1',
          payload: VisitaModel.aJson(visitaPrueba()),
        ),
      );

      expect((r as Fallo<void>).failure, isA<DatosInvalidosFailure>());
    });

    Future<Failure> falloConCodigo(String codigo) async {
      final mock = _FirestoreMock();
      when(
        () => mock.collection(any()),
      ).thenThrow(FirebaseException(plugin: 'cloud_firestore', code: codigo));
      final r = await VisitaFirestoreDataSource(mock).enviar(
        _entrada(
          entidad: TipoEntidadSync.visita,
          id: 'v1',
          payload: VisitaModel.aJson(visitaPrueba()),
        ),
      );
      return (r as Fallo<void>).failure;
    }

    test('unavailable es SinConexion (recuperable)', () async {
      expect(await falloConCodigo('unavailable'), isA<SinConexionFailure>());
    });

    test('deadline-exceeded es TiempoAgotado (recuperable)', () async {
      expect(
        await falloConCodigo('deadline-exceeded'),
        isA<TiempoAgotadoFailure>(),
      );
    });

    test('permission-denied es NoAutorizado (no recuperable)', () async {
      expect(
        await falloConCodigo('permission-denied'),
        isA<NoAutorizadoFailure>(),
      );
    });
  });
}
