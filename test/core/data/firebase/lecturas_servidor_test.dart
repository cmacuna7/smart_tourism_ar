// ignore_for_file: subtype_of_sealed_class
// H9: las lecturas del catálogo y del perfil exigen el servidor para que una
// red sin salida no devuelva una caché vacía como éxito.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_tourism_ar/features/atractivos/data/datasources/remote/atractivo_firestore_datasource.dart';
import 'package:smart_tourism_ar/features/auth/data/datasources/remote/usuario_remote_datasource.dart';

class _FirestoreMock extends Mock implements FirebaseFirestore {}

class _ColeccionMock extends Mock
    implements CollectionReference<Map<String, dynamic>> {}

class _DocumentoMock extends Mock
    implements DocumentReference<Map<String, dynamic>> {}

class _ConsultaMock extends Mock implements Query<Map<String, dynamic>> {}

void main() {
  setUpAll(() => registerFallbackValue(const GetOptions()));

  test('el perfil se lee con Source.server', () async {
    final firestore = _FirestoreMock();
    final coleccion = _ColeccionMock();
    final documento = _DocumentoMock();
    final vacio = await FakeFirebaseFirestore().doc('usuarios/u1').get();
    when(() => firestore.collection('usuarios')).thenReturn(coleccion);
    when(() => coleccion.doc('u1')).thenReturn(documento);
    when(() => documento.get(any())).thenAnswer((_) async => vacio);

    final perfil = await UsuarioFirestoreDataSource(firestore).obtener('u1');

    expect(perfil, isNull);
    final opciones =
        verify(() => documento.get(captureAny())).captured.single as GetOptions;
    expect(opciones.source, Source.server);
  });

  test('el ancla del cursor y el catálogo se leen con Source.server', () async {
    final firestore = _FirestoreMock();
    final coleccion = _ColeccionMock();
    final documento = _DocumentoMock();
    final consulta = _ConsultaMock();
    final fake = FakeFirebaseFirestore();
    final vacio = await fake.doc('atractivos/a').get();
    final consultaVacia = await fake.collection('atractivos').limit(1).get();
    when(() => firestore.collection('atractivos')).thenReturn(coleccion);
    when(() => coleccion.doc('a')).thenReturn(documento);
    when(() => documento.get(any())).thenAnswer((_) async => vacio);
    when(() => coleccion.orderBy(any())).thenReturn(consulta);
    when(() => consulta.orderBy(any<Object>())).thenReturn(consulta);
    when(
      () => consulta.where(
        any<Object>(),
        isGreaterThanOrEqualTo: any(named: 'isGreaterThanOrEqualTo'),
      ),
    ).thenReturn(consulta);
    when(() => consulta.limit(any())).thenReturn(consulta);
    when(() => consulta.get(any())).thenAnswer((_) async => consultaVacia);

    await AtractivoFirestoreDataSource(
      firestore,
      () => null,
    ).obtenerLote(despuesDe: (fechaUtc: DateTime.utc(2026), id: 'a'));

    final ancla =
        verify(() => documento.get(captureAny())).captured.single as GetOptions;
    final lote =
        verify(() => consulta.get(captureAny())).captured.single as GetOptions;
    expect(ancla.source, Source.server);
    expect(lote.source, Source.server);
  });
}
