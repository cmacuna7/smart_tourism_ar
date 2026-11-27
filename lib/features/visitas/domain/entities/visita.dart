enum OrigenVisita { reconocimiento, manual, geolocalizacion }

/// Registro de un atractivo visitado (docs/03, sección 2).
/// No es `const` porque valida la fecha UTC.
final class Visita {
  Visita({
    required this.id,
    required this.usuarioId,
    required this.atractivoId,
    required this.fechaUtc,
    required this.origen,
    this.reconocimientoId,
  }) : assert(id.isNotEmpty, 'El id es obligatorio'),
       assert(fechaUtc.isUtc, 'La fecha debe estar en UTC');

  /// UUID v4 generado en el cliente.
  final String id;
  final String usuarioId;
  final String atractivoId;
  final DateTime fechaUtc;
  final OrigenVisita origen;
  final String? reconocimientoId;
}
