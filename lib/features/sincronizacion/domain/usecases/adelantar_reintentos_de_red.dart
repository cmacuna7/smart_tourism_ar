import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/auth/domain/repositories/auth_repository.dart';
import 'package:smart_tourism_ar/features/sincronizacion/domain/repositories/sincronizacion_repository.dart';

/// Al recuperar la red, hace vencer ya las operaciones del usuario actual que
/// esperaban por un fallo de red o un timeout (RNF-08: enviar en <= 60 s).
final class AdelantarReintentosDeRed {
  const AdelantarReintentosDeRed(this._auth, this._sincronizacion);

  final AuthRepository _auth;
  final SincronizacionRepository _sincronizacion;

  Future<Resultado<void>> call() {
    final usuario = _auth.usuarioActual;
    if (usuario == null) {
      return Future.value(const Fallo(NoAutorizadoFailure()));
    }
    return _sincronizacion.adelantarReintentosDeRed(usuario.id);
  }
}
