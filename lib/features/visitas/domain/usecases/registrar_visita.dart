import 'package:smart_tourism_ar/core/domain/puertos/generador_ids.dart';
import 'package:smart_tourism_ar/core/domain/puertos/reloj.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/auth/domain/repositories/auth_repository.dart';
import 'package:smart_tourism_ar/features/visitas/domain/entities/visita.dart';
import 'package:smart_tourism_ar/features/visitas/domain/repositories/visita_repository.dart';
import 'package:smart_tourism_ar/features/visitas/domain/value_objects/resultado_registro_visita.dart';

/// Registra una visita por acción explícita, sin duplicar dentro de la
/// ventana de 24 h por atractivo (RF-08, S-03). La atomicidad la garantiza
/// `VisitaRepository.registrar`, no una comprobación previa.
final class RegistrarVisita {
  const RegistrarVisita(this._auth, this._visitas, this._reloj, this._ids);

  final AuthRepository _auth;
  final VisitaRepository _visitas;
  final Reloj _reloj;
  final GeneradorIds _ids;

  Future<Resultado<ResultadoRegistroVisita>> call({
    required String atractivoId,
    String? reconocimientoId,
  }) async {
    final usuario = _auth.usuarioActual;
    if (usuario == null) return const Fallo(NoAutorizadoFailure());
    final ahora = _reloj.ahoraUtc();
    final visita = Visita(
      id: _ids.nuevo(),
      usuarioId: usuario.id,
      atractivoId: atractivoId,
      fechaUtc: ahora,
      origen: reconocimientoId == null
          ? OrigenVisita.manual
          : OrigenVisita.reconocimiento,
      reconocimientoId: reconocimientoId,
    );
    final insertada = await _visitas.registrar(
      visita,
      ventanaDesdeUtc: ahora.subtract(kVentanaVisitaDuplicada),
    );
    return switch (insertada) {
      Fallo(:final failure) => Fallo(failure),
      Exito(valor: true) => Exito(VisitaRegistrada(visita)),
      Exito() => _visitaPrevia(usuario.id, atractivoId),
    };
  }

  Future<Resultado<ResultadoRegistroVisita>> _visitaPrevia(
    String usuarioId,
    String atractivoId,
  ) async {
    final previa = await _visitas.obtenerUltima(
      usuarioId: usuarioId,
      atractivoId: atractivoId,
    );
    return switch (previa) {
      Fallo(:final failure) => Fallo(failure),
      Exito(valor: final visita?) => Exito(YaRegistradaRecientemente(visita)),
      Exito() => const Fallo(DesconocidoFailure()),
    };
  }
}
