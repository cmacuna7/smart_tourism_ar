import 'dart:async';

import 'package:smart_tourism_ar/core/domain/puertos/monitor_conectividad.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/tipo_entidad_sync.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/auth/domain/repositories/auth_repository.dart';
import 'package:smart_tourism_ar/features/auth/domain/value_objects/resultado_cierre_sesion.dart';
import 'package:smart_tourism_ar/features/sincronizacion/domain/repositories/sincronizacion_repository.dart';

/// Tope de espera de la sincronización previa al cierre (plan 5.4).
const Duration kTopeSincronizacionCierre = Duration(seconds: 15);

/// Cierra la sesión sin perder operaciones pendientes sin avisar (P-05).
final class CerrarSesion {
  const CerrarSesion(
    this._auth,
    this._sincronizacion,
    this._conectividad, [
    this._tope = kTopeSincronizacionCierre,
  ]);

  final AuthRepository _auth;
  final SincronizacionRepository _sincronizacion;
  final MonitorConectividad _conectividad;
  final Duration _tope;

  Future<Resultado<ResultadoCierreSesion>> call({
    bool descartarPendientes = false,
  }) async {
    final usuario = _auth.usuarioActual;
    if (usuario != null && !descartarPendientes) {
      final pendientes = await _pendientesTrasSincronizar(usuario.id);
      switch (pendientes) {
        case Fallo<int>(:final failure):
          return Fallo(failure);
        case Exito<int>(:final valor) when valor > 0:
          return Exito(HayPendientes(valor));
        case Exito<int>():
          break;
      }
    }
    final cierre = await _auth.cerrarSesion();
    return cierre.when<Resultado<ResultadoCierreSesion>>(
      exito: (_) => const Exito(SesionCerrada()),
      fallo: Fallo.new,
    );
  }

  Future<Resultado<int>> _pendientesTrasSincronizar(String usuarioId) async {
    final antes = await _contarPendientes(usuarioId);
    final hayPendientes = antes is Exito<int> && antes.valor > 0;
    if (!hayPendientes || !await _conectividad.hayConexion) return antes;
    try {
      await _esperarYSincronizar(usuarioId).timeout(_tope);
    } on TimeoutException {
      // Se agotó el tope: lo que quede en cola se informa al usuario.
    }
    return _contarPendientes(usuarioId);
  }

  /// Una ejecución en curso no se descarta: se espera su fin y luego se
  /// sincroniza lo que haya quedado, todo dentro del mismo tope. Un envío en
  /// vuelo puede terminar tras el tope o tras el cierre: el despachador debe
  /// ser idempotente.
  Future<void> _esperarYSincronizar(String usuarioId) async {
    await _sincronizacion.esperarFin();
    await _sincronizacion.sincronizarPendientes(usuarioId);
  }

  Future<Resultado<int>> _contarPendientes(String usuarioId) async {
    var total = 0;
    for (final entidad in TipoEntidadSync.values) {
      final ids = await _sincronizacion.idsPendientes(
        usuarioId: usuarioId,
        entidad: entidad,
      );
      switch (ids) {
        case Fallo<Set<String>>(:final failure):
          return Fallo(failure);
        case Exito<Set<String>>(:final valor):
          total += valor.length;
      }
    }
    return Exito(total);
  }
}
