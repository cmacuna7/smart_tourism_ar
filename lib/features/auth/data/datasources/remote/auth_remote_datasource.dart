import 'package:firebase_auth/firebase_auth.dart';

/// Cuenta de Firebase Auth reducida a lo que necesita `data`. El correo puede
/// faltar en proveedores sin correo; el nombre es el `displayName` opcional.
typedef CuentaAuth = ({String uid, String? correo, String? nombre});

/// Fuente remota de autenticación (Firebase Auth). Las implementaciones dejan
/// pasar las excepciones del SDK: `AuthRepositoryImpl` aplica el timeout y las
/// traduce a `Failure`.
abstract class AuthRemoteDataSource {
  CuentaAuth? get cuentaActual;

  /// Cuenta autenticada o `null`; emite al suscribirse y en cada cambio.
  Stream<CuentaAuth?> observarCuenta();

  /// Crea la cuenta y guarda el nombre en el perfil de Auth (best-effort).
  Future<CuentaAuth> registrar({
    required String correo,
    required String contrasena,
    required String nombre,
  });

  Future<CuentaAuth> iniciarSesion({
    required String correo,
    required String contrasena,
  });

  Future<void> cerrarSesion();

  Future<void> enviarRecuperacion(String correo);
}

/// Implementación con `FirebaseAuth`.
final class AuthFirebaseDataSource implements AuthRemoteDataSource {
  const AuthFirebaseDataSource(this._auth);

  final FirebaseAuth _auth;

  @override
  CuentaAuth? get cuentaActual => _aCuenta(_auth.currentUser);

  @override
  Stream<CuentaAuth?> observarCuenta() =>
      _auth.authStateChanges().map(_aCuenta);

  @override
  Future<CuentaAuth> registrar({
    required String correo,
    required String contrasena,
    required String nombre,
  }) async {
    final credencial = await _auth.createUserWithEmailAndPassword(
      email: correo,
      password: contrasena,
    );
    final usuario = credencial.user!;
    await _guardarNombre(usuario, nombre);
    return (uid: usuario.uid, correo: usuario.email, nombre: nombre);
  }

  /// El nombre en Auth permite autorreparar el perfil de Firestore si su
  /// creación falla; si esta llamada falla no se aborta el registro.
  Future<void> _guardarNombre(User usuario, String nombre) async {
    try {
      await usuario.updateDisplayName(nombre);
    } on FirebaseException {
      // Best-effort: el perfil de Firestore lleva el nombre definitivo.
    }
  }

  @override
  Future<CuentaAuth> iniciarSesion({
    required String correo,
    required String contrasena,
  }) async {
    final credencial = await _auth.signInWithEmailAndPassword(
      email: correo,
      password: contrasena,
    );
    return _aCuenta(credencial.user)!;
  }

  @override
  Future<void> cerrarSesion() => _auth.signOut();

  @override
  Future<void> enviarRecuperacion(String correo) =>
      _auth.sendPasswordResetEmail(email: correo);

  CuentaAuth? _aCuenta(User? usuario) {
    if (usuario == null) return null;
    return (
      uid: usuario.uid,
      correo: usuario.email,
      nombre: usuario.displayName,
    );
  }
}
