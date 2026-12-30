import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/viewmodels/estado_control_narracion.dart';

/// Texto para el usuario de cada aviso de narración (sin detalles internos).
String mensajeAvisoNarracion(AvisoNarracion aviso) => switch (aviso) {
  AvisoNarracion.sinVoz => kAvisoSinVoz,
  AvisoNarracion.sinMotor => kAvisoSinMotorVoz,
  AvisoNarracion.error => kAvisoErrorNarracion,
  AvisoNarracion.pausaNoDisponible => kAvisoPausaNoDisponible,
};
