import 'package:smart_tourism_ar/features/reconocimiento/domain/value_objects/prediccion_imagen.dart';

/// Datos necesarios para registrar un reconocimiento ya estable.
final class ConfirmacionReconocimiento {
  const ConfirmacionReconocimiento({
    required this.usuarioId,
    required this.prediccion,
    required this.versionModelo,
    required this.umbralAplicado,
  });

  final String usuarioId;
  final PrediccionImagen prediccion;
  final String versionModelo;
  final double umbralAplicado;
}
