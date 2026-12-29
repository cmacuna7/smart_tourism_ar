import 'package:flutter/material.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';

/// Temas Material 3 de la aplicación (docs/04, secciones 2 y 4): esquema desde
/// la semilla coral, con crema, lavanda y menta fijados en el tema claro, y
/// titulares en serif. Ningún widget fija colores o tamaños por su cuenta.
abstract final class TemaApp {
  static ThemeData get claro => _construir(_esquemaClaro());

  static ThemeData get oscuro => _construir(
    ColorScheme.fromSeed(seedColor: kColorSemilla, brightness: Brightness.dark),
  );

  static ColorScheme _esquemaClaro() {
    return ColorScheme.fromSeed(seedColor: kColorSemilla).copyWith(
      primary: kColorCoralAccion,
      onPrimary: kColorSobreCoral,
      surface: kColorCrema,
      surfaceContainerLowest: kColorTarjeta,
      onSurface: kColorTextoPrincipal,
      secondaryContainer: kColorLavanda,
      onSecondaryContainer: kColorTextoPrincipal,
      tertiaryContainer: kColorMenta,
      onTertiaryContainer: kColorTextoPrincipal,
    );
  }

  static ThemeData _construir(ColorScheme esquema) {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: esquema,
      materialTapTargetSize: MaterialTapTargetSize.padded,
    );
    return base.copyWith(
      textTheme: _textosConTitularesSerif(base.textTheme, esquema),
      cardTheme: _tarjetas(esquema),
      filledButtonTheme: FilledButtonThemeData(style: _estiloBoton()),
      outlinedButtonTheme: OutlinedButtonThemeData(style: _estiloBoton()),
      inputDecorationTheme: _campos(esquema),
    );
  }

  /// Titulares (display y headline) en la serif empaquetada; el resto conserva
  /// la sans por defecto. La serif solo tiene peso regular: se evita la
  /// negrita sintética.
  static TextTheme _textosConTitularesSerif(TextTheme base, ColorScheme e) {
    final textos = base.apply(
      bodyColor: e.onSurface,
      displayColor: e.onSurface,
    );
    TextStyle? serif(TextStyle? estilo) => estilo?.copyWith(
      fontFamily: kFuenteTitulares,
      fontWeight: FontWeight.w400,
    );
    return textos.copyWith(
      displayLarge: serif(textos.displayLarge),
      displayMedium: serif(textos.displayMedium),
      displaySmall: serif(textos.displaySmall),
      headlineLarge: serif(textos.headlineLarge),
      headlineMedium: serif(textos.headlineMedium),
      headlineSmall: serif(textos.headlineSmall),
    );
  }

  static CardThemeData _tarjetas(ColorScheme e) => CardThemeData(
    color: e.surfaceContainerLowest,
    elevation: 0,
    margin: EdgeInsets.zero,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(Radios.tarjeta),
    ),
  );

  static ButtonStyle _estiloBoton() => const ButtonStyle(
    minimumSize: WidgetStatePropertyAll(Size(kAreaTactilMinima, kAltoBoton)),
    shape: WidgetStatePropertyAll(StadiumBorder()),
  );

  static InputDecorationTheme _campos(ColorScheme e) {
    OutlineInputBorder borde(Color color, double grosor) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(Radios.campo),
      borderSide: BorderSide(color: color, width: grosor),
    );
    return InputDecorationTheme(
      filled: true,
      fillColor: e.surface,
      enabledBorder: borde(e.outline, 1),
      focusedBorder: borde(e.primary, 2),
      errorBorder: borde(e.error, 1),
      focusedErrorBorder: borde(e.error, 2),
      disabledBorder: borde(e.outlineVariant, 1),
    );
  }
}
