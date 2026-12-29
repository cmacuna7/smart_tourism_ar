import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_tourism_ar/app/di/puertos_dependencias.dart';
import 'package:smart_tourism_ar/core/data/cola/cola_sincronizacion_local_datasource.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/tipo_entidad_sync.dart';
import 'package:smart_tourism_ar/features/atractivos/data/datasources/local/atractivo_local_datasource.dart';
import 'package:smart_tourism_ar/features/atractivos/data/datasources/local/metadatos_sync_local_datasource.dart';
import 'package:smart_tourism_ar/features/atractivos/data/datasources/remote/atractivo_firestore_datasource.dart';
import 'package:smart_tourism_ar/features/atractivos/data/datasources/remote/atractivo_remote_datasource.dart';
import 'package:smart_tourism_ar/features/auth/data/datasources/local/usuario_local_datasource.dart';
import 'package:smart_tourism_ar/features/auth/data/datasources/remote/auth_remote_datasource.dart';
import 'package:smart_tourism_ar/features/auth/data/datasources/remote/usuario_remote_datasource.dart';
import 'package:smart_tourism_ar/features/favoritos/data/datasources/local/favorito_local_datasource.dart';
import 'package:smart_tourism_ar/features/favoritos/data/datasources/remote/favorito_firestore_datasource.dart';
import 'package:smart_tourism_ar/features/reconocimiento/data/datasources/local/reconocimiento_local_datasource.dart';
import 'package:smart_tourism_ar/features/reconocimiento/data/datasources/remote/reconocimiento_firestore_datasource.dart';
import 'package:smart_tourism_ar/features/sincronizacion/data/datasources/remote/despachador_firestore.dart';
import 'package:smart_tourism_ar/features/sincronizacion/data/datasources/remote/despachador_remoto.dart';
import 'package:smart_tourism_ar/features/sincronizacion/data/politica_reintentos.dart';
import 'package:smart_tourism_ar/features/sincronizacion/data/sincronizador_pendientes.dart';
import 'package:smart_tourism_ar/features/visitas/data/datasources/local/visita_local_datasource.dart';
import 'package:smart_tourism_ar/features/visitas/data/datasources/remote/visita_firestore_datasource.dart';
import 'package:sqflite/sqflite.dart';

/// Providers de infraestructura y de datasources: el único lugar que conoce
/// `data` junto con `overrides_produccion.dart` (regla del diagrama 02, 5.1).

/// Base SQLite abierta al arrancar (la apertura es asíncrona): se sobrescribe
/// con la instancia ya abierta, y se cierra al liberar el contenedor.
final baseDatosProvider = Provider<Database>(
  (ref) => throw UnimplementedError('Se sobrescribe con la base abierta'),
);

final firebaseAuthProvider = Provider<FirebaseAuth>(
  (ref) => FirebaseAuth.instance,
);

final firestoreProvider = Provider<FirebaseFirestore>(
  (ref) => FirebaseFirestore.instance,
);

/// Cola local compartida por visitas, favoritos, reconocimientos y el
/// sincronizador. Su canal de avisos se cierra con el contenedor.
final colaSincronizacionProvider = Provider<ColaSincronizacionLocalDataSource>((
  ref,
) {
  final cola = ColaSincronizacionLocalDataSource(ref.watch(baseDatosProvider));
  ref.onDispose(cola.cerrar);
  return cola;
});

final usuarioLocalProvider = Provider<UsuarioLocalDataSource>(
  (ref) => UsuarioLocalDataSource(ref.watch(baseDatosProvider)),
);

final atractivoLocalProvider = Provider<AtractivoLocalDataSource>(
  (ref) => AtractivoLocalDataSource(ref.watch(baseDatosProvider)),
);

final metadatosSyncProvider = Provider<MetadatosSyncLocalDataSource>(
  (ref) => MetadatosSyncLocalDataSource(ref.watch(baseDatosProvider)),
);

final visitaLocalProvider = Provider<VisitaLocalDataSource>(
  (ref) => VisitaLocalDataSource(
    ref.watch(baseDatosProvider),
    ref.watch(colaSincronizacionProvider),
  ),
);

final favoritoLocalProvider = Provider<FavoritoLocalDataSource>(
  (ref) => FavoritoLocalDataSource(
    ref.watch(baseDatosProvider),
    ref.watch(colaSincronizacionProvider),
  ),
);

final reconocimientoLocalProvider = Provider<ReconocimientoLocalDataSource>(
  (ref) => ReconocimientoLocalDataSource(
    ref.watch(baseDatosProvider),
    ref.watch(colaSincronizacionProvider),
  ),
);

final authRemotoProvider = Provider<AuthRemoteDataSource>(
  (ref) => AuthFirebaseDataSource(ref.watch(firebaseAuthProvider)),
);

final usuarioRemotoProvider = Provider<UsuarioRemoteDataSource>(
  (ref) => UsuarioFirestoreDataSource(ref.watch(firestoreProvider)),
);

final atractivoRemotoProvider = Provider<AtractivoRemoteDataSource>((ref) {
  final auth = ref.watch(firebaseAuthProvider);
  return AtractivoFirestoreDataSource(
    ref.watch(firestoreProvider),
    () => auth.currentUser?.uid,
  );
});

final despachadorRemotoProvider = Provider<DespachadorRemoto>((ref) {
  final firestore = ref.watch(firestoreProvider);
  return DespachadorFirestore({
    TipoEntidadSync.visita: VisitaFirestoreDataSource(firestore),
    TipoEntidadSync.favorito: FavoritoFirestoreDataSource(
      firestore,
      ref.watch(favoritoLocalProvider).alinearDesdeServidor,
    ),
    TipoEntidadSync.reconocimiento: ReconocimientoFirestoreDataSource(
      firestore,
    ),
  });
});

/// Único sincronizador de la app (hallazgo N2): al ser un provider sin
/// `autoDispose`, todos los usos comparten la misma instancia y el mismo
/// candado de "una pasada a la vez".
final sincronizadorPendientesProvider = Provider<SincronizadorPendientes>(
  (ref) => SincronizadorPendientes(
    ref.watch(colaSincronizacionProvider),
    ref.watch(despachadorRemotoProvider),
    PoliticaReintentos(),
    ref.watch(relojProvider),
  ),
);
