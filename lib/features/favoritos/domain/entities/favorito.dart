/// Relación usuario-atractivo marcada como favorita (docs/03, sección 2).
/// No es `const` porque valida la fecha UTC.
final class Favorito {
  Favorito({
    required this.usuarioId,
    required this.atractivoId,
    required this.fechaUtc,
  }) : assert(usuarioId.isNotEmpty, 'El usuario es obligatorio'),
       assert(atractivoId.isNotEmpty, 'El atractivo es obligatorio'),
       assert(fechaUtc.isUtc, 'La fecha debe estar en UTC');

  final String usuarioId;

  /// Identidad: `(usuarioId, atractivoId)`.
  final String atractivoId;
  final DateTime fechaUtc;
}
