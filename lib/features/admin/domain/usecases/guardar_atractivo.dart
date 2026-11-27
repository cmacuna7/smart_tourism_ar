import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/repositories/atractivo_repository.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/validaciones/validar_atractivo.dart';
import 'package:smart_tourism_ar/features/auth/domain/entities/usuario.dart';
import 'package:smart_tourism_ar/features/auth/domain/repositories/auth_repository.dart';

/// Crea o actualiza un atractivo (RF-09). Valida los datos de forma explícita
/// (los `assert` de la entidad no existen en release). El rol se comprueba aquí solo por
/// experiencia de usuario: las reglas del servidor tienen la última palabra.
final class GuardarAtractivo {
  const GuardarAtractivo(this._auth, this._atractivos);

  final AuthRepository _auth;
  final AtractivoRepository _atractivos;

  Future<Resultado<AtractivoTuristico>> call(AtractivoTuristico atractivo) {
    if (_auth.usuarioActual?.rol != RolUsuario.administrador) {
      return Future.value(const Fallo(NoAutorizadoFailure()));
    }
    final errores = validarAtractivo(CandidatoAtractivo.deEntidad(atractivo));
    if (errores.isNotEmpty) {
      return Future.value(Fallo(ValidacionFailure(errores)));
    }
    return _atractivos.guardar(atractivo);
  }
}
