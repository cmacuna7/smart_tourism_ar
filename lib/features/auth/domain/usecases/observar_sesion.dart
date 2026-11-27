import 'package:smart_tourism_ar/features/auth/domain/entities/usuario.dart';
import 'package:smart_tourism_ar/features/auth/domain/repositories/auth_repository.dart';

/// Emite el usuario actual cada vez que cambia la sesión (RF-01).
final class ObservarSesion {
  const ObservarSesion(this._auth);

  final AuthRepository _auth;

  Stream<Usuario?> call() => _auth.observarSesion();
}
