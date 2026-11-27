import 'package:smart_tourism_ar/features/auth/domain/repositories/auth_repository.dart';
import 'package:smart_tourism_ar/features/sincronizacion/domain/repositories/sincronizacion_repository.dart';

/// Cantidad de operaciones pendientes del usuario actual (insignia de la UI).
final class ObservarPendientes {
  const ObservarPendientes(this._auth, this._sincronizacion);

  final AuthRepository _auth;
  final SincronizacionRepository _sincronizacion;

  /// Sin sesión emite un único 0.
  Stream<int> call() {
    final usuario = _auth.usuarioActual;
    if (usuario == null) return Stream.value(0);
    return _sincronizacion.observarPendientes(usuario.id);
  }
}
