// La capa de composición debe resolver todos los providers de contrato: ninguno
// puede quedar sin sobrescribir (UnimplementedError en ejecución).
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_tourism_ar/app/di/arranque.dart';
import 'package:smart_tourism_ar/app/di/disparador_dependencias.dart';
import 'package:smart_tourism_ar/app/di/overrides_produccion.dart';
import 'package:smart_tourism_ar/app/di/proveedores_infraestructura.dart';
import 'package:smart_tourism_ar/app/di/puertos_dependencias.dart';
import 'package:smart_tourism_ar/features/atractivos/data/datasources/remote/atractivo_firestore_datasource.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/adaptadores/narrador_voz_flutter_tts.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/viewmodels/atractivos_dependencias.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/auth_dependencias.dart';
import 'package:smart_tourism_ar/features/favoritos/presentation/viewmodels/favoritos_dependencias.dart';
import 'package:smart_tourism_ar/features/reconocimiento/presentation/viewmodels/reconocimiento_dependencias.dart';
import 'package:smart_tourism_ar/features/sincronizacion/presentation/viewmodels/sincronizacion_dependencias.dart';
import 'package:smart_tourism_ar/features/visitas/presentation/viewmodels/visitas_dependencias.dart';

import '../../fakes/entorno_bd.dart';

class _AuthMock extends Mock implements FirebaseAuth {}

class _FirestoreMock extends Mock implements FirebaseFirestore {}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    registerFallbackValue(const Settings());
  });

  group('crearOverridesProduccion', () {
    late EntornoBd entorno;
    late ProviderContainer contenedor;

    setUp(() async {
      entorno = await EntornoBd.crear();
      final auth = _AuthMock();
      when(auth.authStateChanges)
          .thenAnswer((_) => const Stream<User?>.empty());
      when(() => auth.currentUser).thenReturn(null);
      contenedor = ProviderContainer(
        overrides: [
          baseDatosProvider.overrideWithValue(entorno.db),
          firebaseAuthProvider.overrideWithValue(auth),
          firestoreProvider.overrideWithValue(FakeFirebaseFirestore()),
          ...crearOverridesProduccion(),
        ],
        retry: sinReintentos,
      );
    });

    tearDown(() async {
      contenedor.dispose();
      await entorno.cerrar();
    });

    test('resuelve todos los contratos sin UnimplementedError', () {
      final resueltos = <Object>[
        contenedor.read(relojProvider),
        contenedor.read(generadorIdsProvider),
        contenedor.read(monitorConectividadProvider),
        contenedor.read(authRepositoryProvider),
        contenedor.read(atractivoRepositoryProvider),
        contenedor.read(visitaRepositoryProvider),
        contenedor.read(favoritoRepositoryProvider),
        contenedor.read(reconocimientoRepositoryProvider),
        contenedor.read(sincronizacionRepositoryProvider),
        contenedor.read(disparadorSincronizacionProvider),
      ];

      expect(resueltos, everyElement(isNotNull));
    });

    test('el narrador de voz de producción usa flutter_tts', () {
      final suscripcion = contenedor.listen(narradorVozProvider, (_, _) {});
      addTearDown(suscripcion.close);

      expect(suscripcion.read(), isA<NarradorVozFlutterTts>());
    });

    test('el sincronizador y el catálogo remoto son únicos y reales', () {
      expect(
        contenedor.read(sincronizadorPendientesProvider),
        same(contenedor.read(sincronizadorPendientesProvider)),
      );
      expect(
        contenedor.read(atractivoRemotoProvider),
        isA<AtractivoFirestoreDataSource>(),
      );
    });

    test('sin sobrescribir la base el provider falla de forma explícita', () {
      final sinBase = ProviderContainer(retry: sinReintentos);
      addTearDown(sinBase.dispose);

      expect(() => sinBase.read(baseDatosProvider), throwsA(anything));
    });
  });

  group('configurarFirebase', () {
    late _FirestoreMock firestore;
    late _AuthMock auth;

    setUp(() {
      firestore = _FirestoreMock();
      auth = _AuthMock();
      when(() => auth.useAuthEmulator(any(), any())).thenAnswer((_) async {});
    });

    test('desactiva la persistencia de Firestore', () async {
      await configurarFirebase(firestore: firestore, auth: auth);

      final ajustes =
          verify(() => firestore.settings = captureAny()).captured.single
              as Settings;
      expect(ajustes.persistenceEnabled, isFalse);
    });

    test('sin la bandera no toca los emuladores', () async {
      await configurarFirebase(firestore: firestore, auth: auth);

      verifyNever(() => firestore.useFirestoreEmulator(any(), any()));
      verifyNever(() => auth.useAuthEmulator(any(), any()));
    });

    test('con la bandera apunta a los emuladores locales', () async {
      await configurarFirebase(
        firestore: firestore,
        auth: auth,
        usarEmuladores: true,
      );

      verify(
        () => firestore.useFirestoreEmulator(
          kHostEmuladores,
          kPuertoEmuladorFirestore,
        ),
      ).called(1);
      verify(() => auth.useAuthEmulator(kHostEmuladores, kPuertoEmuladorAuth))
          .called(1);
    });

    test('por defecto (sin dart-define) los emuladores están apagados', () {
      expect(kUsarEmuladores, isFalse);
    });
  });
}
