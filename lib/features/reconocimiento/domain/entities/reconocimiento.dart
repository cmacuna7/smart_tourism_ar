/// Identificación positiva de un atractivo con la cámara (docs/03, sección 2).
/// No es `const` porque valida rangos y la fecha UTC.
final class Reconocimiento {
  Reconocimiento({
    required this.id,
    required this.usuarioId,
    required this.atractivoId,
    required this.etiqueta,
    required this.confianza,
    required this.umbralAplicado,
    required this.versionModelo,
    required this.fechaUtc,
  }) : assert(id.isNotEmpty, 'El id es obligatorio'),
       assert(etiqueta.isNotEmpty, 'La etiqueta es obligatoria'),
       assert(confianza >= 0 && confianza <= 1, 'Confianza fuera de 0..1'),
       assert(
         umbralAplicado >= 0 && umbralAplicado <= 1,
         'Umbral fuera de 0..1',
       ),
       assert(fechaUtc.isUtc, 'La fecha debe estar en UTC');

  /// UUID v4 generado en el cliente.
  final String id;
  final String usuarioId;
  final String atractivoId;
  final String etiqueta;

  /// 0..1.
  final double confianza;

  /// 0..1.
  final double umbralAplicado;

  /// Por ejemplo `1.0.0`.
  final String versionModelo;
  final DateTime fechaUtc;
}
