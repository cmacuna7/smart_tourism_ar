import 'dart:ui' show Color;

/// Color semilla del esquema Material 3: coral de la guía de diseño
/// (docs/04, sección 2). Con el crema, la lavanda y la menta forma la paleta
/// fija de la app; el resto del esquema sale de `ColorScheme.fromSeed`.
const Color kColorSemilla = Color(0xFFE8566F);

/// Coral oscurecido para botones con texto blanco: el [kColorSemilla] puro
/// da menos de 4.5:1 con blanco (docs/04, nota de contraste). Lo verifica
/// `test/core/theme/contraste_test.dart`.
const Color kColorCoralAccion = Color(0xFFC62F4B);

/// Texto e iconos sobre [kColorCoralAccion].
const Color kColorSobreCoral = Color(0xFFFFFFFF);

/// Fondo de las pantallas (crema cálido).
const Color kColorCrema = Color(0xFFF6F0E9);

/// Tarjetas y hojas de contenido.
const Color kColorTarjeta = Color(0xFFFFFFFF);

/// Lavanda: contenedor secundario (rejilla de categorías, cabeceras).
const Color kColorLavanda = Color(0xFFCFC9F7);

/// Menta: contenedor terciario (etiquetas destacadas).
const Color kColorMenta = Color(0xFFB4E9E2);

/// Texto principal, casi negro.
const Color kColorTextoPrincipal = Color(0xFF1B1B1F);

/// Tamaño táctil mínimo recomendado (WCAG 2.2 / Material), en dp.
const double kAreaTactilMinima = 48;

/// Tamaño del icono de marca en la pantalla de arranque, en dp.
const double kTamanoIconoMarca = 96;

/// Alto de los botones principales, en dp.
const double kAltoBoton = 56;

/// Diámetro del indicador de progreso dentro de botones, en dp.
const double kTamanoIndicadorBoton = 20;

/// Diámetro del avatar con inicial, en dp.
const double kTamanoAvatar = 48;

/// Anchura máxima del contenido de formularios en pantallas anchas, en dp.
const double kAnchoMaximoFormulario = 480;

/// Alto de la barra de navegación flotante, en dp.
const double kAltoBarraFlotante = 72;

/// Diámetro del botón central de reconocimiento, en dp.
const double kTamanoBotonCentral = 56;

/// Tamaño de los iconos de estado vacío, en dp.
const double kTamanoIconoEstado = 64;

/// Grosor del indicador de progreso dentro de botones, en dp.
const double kGrosorProgresoBoton = 2.5;

/// Espaciados de la rejilla de 8 dp.
abstract final class Espaciado {
  static const double xs = 4;
  static const double s = 8;
  static const double m = 16;
  static const double l = 24;
  static const double xl = 32;
}

/// Radios de las formas (muy redondeadas, docs/04 sección 1).
abstract final class Radios {
  static const double campo = 20;
  static const double tarjeta = 28;
  static const double hoja = 32;
}

/// Familia tipográfica serif de los titulares (Instrument Serif, SIL OFL),
/// empaquetada en `assets/fonts/`.
const String kFuenteTitulares = 'InstrumentSerif';
