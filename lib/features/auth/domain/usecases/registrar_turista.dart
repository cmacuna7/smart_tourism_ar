import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/core/utils/validadores.dart';
import 'package:smart_tourism_ar/features/auth/domain/entities/usuario.dart';
import 'package:smart_tourism_ar/features/auth/domain/repositories/auth_repository.dart';

/// Registra un turista tras validar los datos de entrada (RF-01).
final class RegistrarTurista {
  const RegistrarTurista(this._auth);

  final AuthRepository _auth;

  Future<Resultado<Usuario>> call({
    required String nombre,
    required String correo,
    required String contrasena,
  }) {
    final errores = reunirErrores({
      'nombre': validarNombreUsuario(nombre),
      'correo': validarCorreo(correo),
      'contrasena': validarContrasenaNueva(contrasena),
    });
    if (errores.isNotEmpty) {
      return Future.value(Fallo(ValidacionFailure(errores)));
    }
    return _auth.registrar(
      nombre: nombre.trim(),
      correo: correo.trim(),
      contrasena: contrasena,
    );
  }
}
