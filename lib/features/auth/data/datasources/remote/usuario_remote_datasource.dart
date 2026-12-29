import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:smart_tourism_ar/core/data/firebase/constantes_firebase.dart';
import 'package:smart_tourism_ar/features/auth/data/models/usuario_firestore_model.dart';

/// Perfil del usuario en `usuarios/{uid}`. Las implementaciones dejan pasar
/// las excepciones del SDK: el repositorio aplica timeout y traducción.
abstract class UsuarioRemoteDataSource {
  /// `null` si el documento no existe.
  Future<PerfilRemoto?> obtener(String uid);

  /// Crea el perfil como `turista`. Falla si ya existe (las reglas solo
  /// permiten crear): llamar solo tras comprobar que no existe.
  Future<void> crear({
    required String uid,
    required String nombre,
    required String correo,
  });
}

/// Implementación con Cloud Firestore.
final class UsuarioFirestoreDataSource implements UsuarioRemoteDataSource {
  const UsuarioFirestoreDataSource(this._firestore);

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _ref(String uid) =>
      _firestore.collection(ColeccionesFirestore.usuarios).doc(uid);

  @override
  Future<PerfilRemoto?> obtener(String uid) async {
    final doc = await _ref(uid).get(soloServidor);
    final datos = doc.data();
    if (!doc.exists || datos == null) return null;
    return UsuarioFirestoreModel.deDocumento(datos);
  }

  @override
  Future<void> crear({
    required String uid,
    required String nombre,
    required String correo,
  }) => _ref(uid).set(
    UsuarioFirestoreModel.aDocumentoCreacion(nombre: nombre, correo: correo),
  );
}
