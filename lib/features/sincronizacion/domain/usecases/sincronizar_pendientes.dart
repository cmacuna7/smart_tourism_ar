import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/auth/domain/repositories/auth_repository.dart';
import 'package:smart_tourism_ar/features/sincronizacion/domain/repositories/sincronizacion_repository.dart';
import 'package:smart_tourism_ar/features/sincronizacion/domain/value_objects/resumen_sincronizacion.dart';

/// Envía las operaciones pendientes del usuario actual (RF-08).
final class SincronizarPendientes {
  const SincronizarPendientes(this._auth, this._sincronizacion);

  final AuthRepository _auth;
  final SincronizacionRepository _sincronizacion;

  Future<Resultado<ResumenSincronizacion>> call() {
    final usuario = _auth.usuarioActual;
    if (usuario == null) {
      return Future.value(const Fallo(NoAutorizadoFailure()));
    }
    return _sincronizacion.sincronizarPendientes(usuario.id);
  }
}
