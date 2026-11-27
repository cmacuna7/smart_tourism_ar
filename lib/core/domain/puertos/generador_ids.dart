/// Generador de identificadores únicos (UUID v4 en producción, determinista
/// en pruebas). Plan de arquitectura, sección 4.1.
abstract class GeneradorIds {
  String nuevo();
}
