/// Valores iniciales de S-08; se calibran con el dataset de validación.
const double kUmbralConfianzaPorDefecto = 0.80;
const int kFotogramasEstablesPorDefecto = 3;
const double kMargenMinimoPorDefecto = 0.15;
const String kEtiquetaNinguno = 'ninguno';
const Duration kTiempoSinCandidatoPorDefecto = Duration(seconds: 10);

/// Parámetros de decisión del reconocimiento (docs/03, sección 5.3).
final class ConfiguracionReconocimiento {
  const ConfiguracionReconocimiento({
    this.umbralConfianza = kUmbralConfianzaPorDefecto,
    this.fotogramasEstables = kFotogramasEstablesPorDefecto,
    this.margenMinimo = kMargenMinimoPorDefecto,
    this.etiquetaNinguno = kEtiquetaNinguno,
    this.tiempoSinCandidato = kTiempoSinCandidatoPorDefecto,
  }) : assert(
         umbralConfianza >= 0 && umbralConfianza <= 1,
         'Umbral fuera de 0..1',
       ),
       assert(fotogramasEstables >= 1, 'Se requiere al menos 1 fotograma'),
       assert(margenMinimo >= 0 && margenMinimo <= 1, 'Margen fuera de 0..1');

  final double umbralConfianza;
  final int fotogramasEstables;
  final double margenMinimo;
  final String etiquetaNinguno;
  final Duration tiempoSinCandidato;
}
