import 'package:smart_tourism_ar/features/atractivos/presentation/adaptadores/narrador_voz.dart';

/// Avisos de la narración, mostrados como mensaje accesible.
enum AvisoNarracion {
  /// Sin voz en español (RF-05-E03).
  sinVoz,

  /// Sin motor de voz en el dispositivo.
  sinMotor,

  /// Falló la reproducción.
  error,

  /// Pausar no es posible en API 24-25: se detuvo la narración (plan A-12).
  pausaNoDisponible,
}

/// Estado inmutable de los controles de narración.
final class EstadoControlNarracion {
  const EstadoControlNarracion({
    this.fase = EstadoNarracion.inactivo,
    this.aviso,
  });

  final EstadoNarracion fase;
  final AvisoNarracion? aviso;

  EstadoControlNarracion conFase(EstadoNarracion nueva) =>
      EstadoControlNarracion(fase: nueva, aviso: aviso);

  EstadoControlNarracion conAviso(AvisoNarracion? nuevo) =>
      EstadoControlNarracion(fase: fase, aviso: nuevo);
}
