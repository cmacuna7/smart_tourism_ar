import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/repositories/atractivo_repository.dart';
import 'package:smart_tourism_ar/features/auth/domain/entities/usuario.dart';
import 'package:smart_tourism_ar/features/auth/domain/repositories/auth_repository.dart';

/// Baja lógica de un atractivo (RF-09). Comprobación de rol solo de UX.
final class DesactivarAtractivo {
  const DesactivarAtractivo(this._auth, this._atractivos);

  final AuthRepository _auth;
  final AtractivoRepository _atractivos;

  Future<Resultado<void>> call({
    required String id,
    required int versionEsperada,
  }) {
    if (_auth.usuarioActual?.rol != RolUsuario.administrador) {
      return Future.value(const Fallo(NoAutorizadoFailure()));
    }
    return _atractivos.desactivar(id: id, versionEsperada: versionEsperada);
  }
}
