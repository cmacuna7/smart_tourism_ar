/// Estado observable de la narración (docs/03, adaptadores de presentación).
enum EstadoNarracion { inactivo, narrando, pausado, error }

/// Motivo por el que no se pudo iniciar la narración (RF-05-E03).
enum FalloNarracion {
  /// No hay voz instalada para español.
  sinVoz,

  /// El dispositivo no tiene un motor de síntesis de voz.
  sinMotor,

  /// El motor rechazó la solicitud o falló.
  fallo,
}

/// Puerto de presentación de la narración por voz. La implementación real usa
/// `flutter_tts`; las pruebas usan un fake. No pertenece a `domain`.
abstract class NarradorVoz {
  /// Cambios de estado. Es un stream de difusión: quien se suscribe recibe
  /// solo los cambios posteriores.
  Stream<EstadoNarracion> get estado;

  /// `true` si el motor puede pausar de verdad. En Android pausar exige
  /// SDK 26 o superior (plan A-12); con minSdk 24, en API 24-25 es `false`.
  Future<bool> admitePausa();

  /// Lee [texto] en español. Devuelve `null` si empezó, o el motivo del fallo.
  Future<FalloNarracion?> hablar(String texto);

  Future<void> pausar();

  /// Continúa una narración pausada.
  Future<void> reanudar();

  /// Detiene la narración y vuelve a `inactivo`. Idempotente.
  Future<void> detener();

  /// Libera el motor y cancela sus callbacks. Idempotente.
  Future<void> liberar();
}
