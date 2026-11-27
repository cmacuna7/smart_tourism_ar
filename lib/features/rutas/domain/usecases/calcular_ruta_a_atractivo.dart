import 'package:smart_tourism_ar/core/domain/puertos/sensor_ubicacion.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/repositories/atractivo_repository.dart';
import 'package:smart_tourism_ar/features/auth/domain/repositories/auth_repository.dart';
import 'package:smart_tourism_ar/features/rutas/domain/entities/ruta.dart';
import 'package:smart_tourism_ar/features/rutas/domain/repositories/ruta_repository.dart';
import 'package:smart_tourism_ar/features/rutas/domain/value_objects/solicitud_ruta.dart';

/// Calcula la ruta desde la ubicación actual hasta un atractivo (RF-07).
final class CalcularRutaAAtractivo {
  const CalcularRutaAAtractivo(
    this._auth,
    this._ubicacion,
    this._atractivos,
    this._rutas,
  );

  final AuthRepository _auth;
  final SensorUbicacion _ubicacion;
  final AtractivoRepository _atractivos;
  final RutaRepository _rutas;

  Future<Resultado<Ruta>> call({
    required String atractivoId,
    PerfilRuta perfil = PerfilRuta.aPie,
  }) async {
    final usuario = _auth.usuarioActual;
    if (usuario == null) return const Fallo(NoAutorizadoFailure());
    final destino = await _atractivos.obtenerPorId(atractivoId);
    final origen = await _ubicacion.obtenerUbicacionActual();
    return switch ((destino, origen)) {
      (Fallo(:final failure), _) => Fallo(failure),
      (_, Fallo(:final failure)) => Fallo(failure),
      (Exito(valor: final d), Exito(valor: final o)) => _calcular(
        SolicitudRuta(
          usuarioId: usuario.id,
          origen: o,
          atractivoDestinoId: atractivoId,
          destino: d.ubicacion,
          perfil: perfil,
        ),
      ),
    };
  }

  Future<Resultado<Ruta>> _calcular(SolicitudRuta solicitud) {
    if (solicitud.origen == solicitud.destino) {
      return Future.value(
        const Fallo(
          ValidacionFailure({'origen': 'El origen y el destino son iguales'}),
        ),
      );
    }
    return _rutas.calcularRuta(solicitud);
  }
}
