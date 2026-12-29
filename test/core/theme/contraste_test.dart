import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/theme/tema_app.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';

import 'contraste.dart';

/// WCAG 2.2 AA: 4.5:1 para texto, 3:1 para componentes y texto grande.
const double kMinimoTexto = 4.5;
const double kMinimoComponente = 3;

typedef _Par = (
  String,
  Color Function(ColorScheme),
  Color Function(ColorScheme),
);

final List<_Par> _paresTexto = [
  ('onPrimary/primary', (s) => s.onPrimary, (s) => s.primary),
  ('onSurface/surface', (s) => s.onSurface, (s) => s.surface),
  (
    'onSurface/surfaceContainerLowest',
    (s) => s.onSurface,
    (s) => s.surfaceContainerLowest,
  ),
  ('onSurfaceVariant/surface', (s) => s.onSurfaceVariant, (s) => s.surface),
  (
    'onSurfaceVariant/surfaceContainerLowest',
    (s) => s.onSurfaceVariant,
    (s) => s.surfaceContainerLowest,
  ),
  (
    'onSecondaryContainer/secondaryContainer',
    (s) => s.onSecondaryContainer,
    (s) => s.secondaryContainer,
  ),
  (
    'onTertiaryContainer/tertiaryContainer',
    (s) => s.onTertiaryContainer,
    (s) => s.tertiaryContainer,
  ),
  (
    'onPrimaryContainer/primaryContainer',
    (s) => s.onPrimaryContainer,
    (s) => s.primaryContainer,
  ),
  ('onError/error', (s) => s.onError, (s) => s.error),
  (
    'onErrorContainer/errorContainer',
    (s) => s.onErrorContainer,
    (s) => s.errorContainer,
  ),
  ('primary/surface (texto de enlace)', (s) => s.primary, (s) => s.surface),
  (
    'primary/surfaceContainerLowest (texto de enlace)',
    (s) => s.primary,
    (s) => s.surfaceContainerLowest,
  ),
  (
    'error/surfaceContainerLowest',
    (s) => s.error,
    (s) => s.surfaceContainerLowest,
  ),
];

final List<_Par> _paresComponente = [
  ('primary/surface', (s) => s.primary, (s) => s.surface),
  ('outline/surface', (s) => s.outline, (s) => s.surface),
  (
    'outline/surfaceContainerLowest',
    (s) => s.outline,
    (s) => s.surfaceContainerLowest,
  ),
];

void main() {
  final temas = {'claro': TemaApp.claro, 'oscuro': TemaApp.oscuro};

  group('razonContraste', () {
    test('blanco sobre negro es 21:1 y es simétrica', () {
      const blanco = Color(0xFFFFFFFF);
      const negro = Color(0xFF000000);
      expect(razonContraste(blanco, negro), closeTo(21, 0.01));
      expect(razonContraste(negro, blanco), closeTo(21, 0.01));
    });

    test('el mismo color da 1:1', () {
      expect(razonContraste(kColorCrema, kColorCrema), closeTo(1, 0.0001));
    });
  });

  group('contraste del coral (docs/04, nota de contraste)', () {
    test('el coral puro de la semilla NO sirve para texto blanco', () {
      expect(
        razonContraste(const Color(0xFFFFFFFF), kColorSemilla),
        lessThan(kMinimoTexto),
      );
    });

    test('el coral de acción con texto blanco cumple AA', () {
      expect(
        razonContraste(kColorSobreCoral, kColorCoralAccion),
        greaterThanOrEqualTo(kMinimoTexto),
      );
    });
  });

  for (final MapEntry(key: nombre, value: tema) in temas.entries) {
    final esquema = tema.colorScheme;

    group('tema $nombre: texto >= 4.5:1', () {
      for (final (etiqueta, frente, fondo) in _paresTexto) {
        test(etiqueta, () {
          expect(
            razonContraste(frente(esquema), fondo(esquema)),
            greaterThanOrEqualTo(kMinimoTexto),
          );
        });
      }
    });

    group('tema $nombre: componentes >= 3:1', () {
      for (final (etiqueta, frente, fondo) in _paresComponente) {
        test(etiqueta, () {
          expect(
            razonContraste(frente(esquema), fondo(esquema)),
            greaterThanOrEqualTo(kMinimoComponente),
          );
        });
      }
    });
  }

  test('los titulares usan la serif empaquetada y el cuerpo no', () {
    final textos = TemaApp.claro.textTheme;
    expect(textos.headlineMedium?.fontFamily, kFuenteTitulares);
    expect(textos.displaySmall?.fontFamily, kFuenteTitulares);
    expect(textos.bodyLarge?.fontFamily, isNot(kFuenteTitulares));
  });
}
