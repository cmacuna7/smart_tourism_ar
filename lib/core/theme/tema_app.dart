import 'package:flutter/material.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';

/// Temas Material 3 de la aplicación, generados desde un color semilla.
abstract final class TemaApp {
  static ThemeData get claro => _construir(Brightness.light);

  static ThemeData get oscuro => _construir(Brightness.dark);

  static ThemeData _construir(Brightness brillo) {
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: kColorSemilla,
        brightness: brillo,
      ),
      materialTapTargetSize: MaterialTapTargetSize.padded,
    );
  }
}
