import 'dart:math' as math;

import 'package:smart_tourism_ar/core/errors/failure.dart';

/// Espera base y tope del backoff exponencial (docs/03, sección 6.7).
const Duration kEsperaBase = Duration(seconds: 2);
const Duration kEsperaMaxima = Duration(seconds: 300);

/// Intentos máximos antes de pasar a `fallida`.
const int kMaxIntentos = 8;

/// Fracción máxima de jitter añadida a la espera (20 %).
const double kJitterMaximo = 0.2;

/// Exponente máximo útil: `2 s x 2^8` ya supera el tope.
const int _exponenteMaximo = 16;

/// Política de reintentos de la cola: `min(2 s x 2^intentos, 300 s)` más
/// jitter de hasta 20 %, máximo 8 intentos. Solo para operaciones idempotentes.
final class PoliticaReintentos {
  PoliticaReintentos([math.Random? aleatorio])
    : _aleatorio = aleatorio ?? math.Random();

  final math.Random _aleatorio;

  /// Espera antes del siguiente intento, tras [intentos] ya realizados.
  Duration espera(int intentos) {
    final exponente = math.min(intentos, _exponenteMaximo);
    final base = kEsperaBase * math.pow(2, exponente).toInt();
    final acotada = base > kEsperaMaxima ? kEsperaMaxima : base;
    final jitter =
        acotada.inMilliseconds * kJitterMaximo * _aleatorio.nextDouble();
    return acotada + Duration(milliseconds: jitter.round());
  }

  /// `true` cuando ya no se deben hacer más intentos automáticos.
  bool agotado(int intentos) => intentos >= kMaxIntentos;

  /// Los errores de autorización o de datos no mejoran al repetir.
  bool esRecuperable(Failure failure) => switch (failure) {
    NoAutorizadoFailure() ||
    ValidacionFailure() ||
    DatosInvalidosFailure() => false,
    _ => true,
  };

  /// Sin red no tiene sentido seguir ni gastar intentos.
  bool esFaltaDeRed(Failure failure) =>
      failure is SinConexionFailure || failure is TiempoAgotadoFailure;
}
