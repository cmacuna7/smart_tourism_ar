/// Giroscopio y magnetómetro (docs/03, sección 6.8).
abstract class SensorOrientacion {
  /// Rumbo en grados, 0..360 respecto al norte.
  Stream<double> observarRumboGrados();
}
