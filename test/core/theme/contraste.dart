import 'dart:math' as math;
import 'dart:ui';

/// Luminancia relativa WCAG 2.x de un color sRGB.
double luminanciaRelativa(Color color) {
  double canal(double valor) => valor <= 0.03928
      ? valor / 12.92
      : math.pow((valor + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * canal(color.r) +
      0.7152 * canal(color.g) +
      0.0722 * canal(color.b);
}

/// Razón de contraste WCAG entre dos colores opacos (1 a 21).
double razonContraste(Color a, Color b) {
  final la = luminanciaRelativa(a);
  final lb = luminanciaRelativa(b);
  final mayor = math.max(la, lb);
  final menor = math.min(la, lb);
  return (mayor + 0.05) / (menor + 0.05);
}
