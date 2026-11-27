import 'dart:ui' show Color;

/// Color semilla del esquema Material 3 (único color fijo de la app).
const Color kColorSemilla = Color(0xFF00695C);

/// Tamaño táctil mínimo recomendado (WCAG 2.2 / Material), en dp.
const double kAreaTactilMinima = 48;

/// Tamaño del icono de marca en la pantalla de arranque, en dp.
const double kTamanoIconoMarca = 96;

/// Espaciados de la rejilla de 8 dp.
abstract final class Espaciado {
  static const double s = 8;
  static const double m = 16;
  static const double l = 24;
  static const double xl = 32;
}
