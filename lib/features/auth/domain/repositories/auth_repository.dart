import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/auth/domain/entities/usuario.dart';

/// Contrato de autenticación (docs/03, sección 6.1).
abstract class AuthRepository {
  Usuario? get usuarioActual;

  Stream<Usuario?> observarSesion();

  Future<Resultado<Usuario>> registrar({
    required String nombre,
    required String correo,
    required String contrasena,
  });

  Future<Resultado<Usuario>> iniciarSesion({
    required String correo,
    required String contrasena,
  });

  Future<Resultado<void>> cerrarSesion();

  /// Posterior al MVP.
  Future<Resultado<void>> recuperarContrasena(String correo);
}
