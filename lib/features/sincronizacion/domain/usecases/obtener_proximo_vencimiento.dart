import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/auth/domain/repositories/auth_repository.dart';
import 'package:smart_tourism_ar/features/sincronizacion/domain/repositories/sincronizacion_repository.dart';

/// Instante del próximo reintento de la cola del usuario actual (para
/// programar el temporizador del disparador). `null` si no hay ninguno.
final class ObtenerProximoVencimiento {
  const ObtenerProximoVencimiento(this._auth, this._sincronizacion);

  final AuthRepository _auth;
  final SincronizacionRepository _sincronizacion;

  Future<Resultado<DateTime?>> call() {
    final usuario = _auth.usuarioActual;
    if (usuario == null) {
      return Future.value(const Fallo(NoAutorizadoFailure()));
    }
    return _sincronizacion.proximoVencimiento(usuario.id);
  }
}
