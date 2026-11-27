/// Salida del clasificador: mejor etiqueta y confianza de la segunda clase.
final class PrediccionImagen {
  const PrediccionImagen({
    required this.etiqueta,
    required this.confianza,
    required this.confianzaSegunda,
  }) : assert(confianza >= 0 && confianza <= 1, 'Confianza fuera de 0..1'),
       assert(
         confianzaSegunda >= 0 && confianzaSegunda <= confianza,
         'La segunda confianza no puede superar a la primera',
       );

  final String etiqueta;

  /// 0..1.
  final double confianza;

  /// Para el margen mínimo entre la primera y la segunda clase.
  final double confianzaSegunda;
}
