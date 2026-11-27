import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/auth/domain/repositories/auth_repository.dart';
import 'package:smart_tourism_ar/features/sincronizacion/domain/repositories/sincronizacion_repository.dart';

/// Devuelve a la cola las operaciones fallidas del usuario actual (RF-08-E10).
final class ReintentarFallidas {
  const ReintentarFallidas(this._auth, this._sincronizacion);

  final AuthRepository _auth;
  final SincronizacionRepository _sincronizacion;

  Future<Resultado<void>> call() {
    final usuario = _auth.usuarioActual;
    if (usuario == null) {
      return Future.value(const Fallo(NoAutorizadoFailure()));
    }
    return _sincronizacion.reintentarFallidas(usuario.id);
  }
}
