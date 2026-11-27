import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/core/utils/validadores.dart';
import 'package:smart_tourism_ar/features/auth/domain/entities/usuario.dart';
import 'package:smart_tourism_ar/features/auth/domain/repositories/auth_repository.dart';

/// Inicia sesión con correo y contraseña (RF-01).
final class IniciarSesion {
  const IniciarSesion(this._auth);

  final AuthRepository _auth;

  Future<Resultado<Usuario>> call({
    required String correo,
    required String contrasena,
  }) {
    final errores = reunirErrores({
      'correo': validarCorreo(correo),
      'contrasena': validarContrasenaPresente(contrasena),
    });
    if (errores.isNotEmpty) {
      return Future.value(Fallo(ValidacionFailure(errores)));
    }
    return _auth.iniciarSesion(correo: correo.trim(), contrasena: contrasena);
  }
}
