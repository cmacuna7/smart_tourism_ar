import 'package:smart_tourism_ar/core/errors/failure.dart';

/// Resultado de una operación: éxito con valor o fallo tipado (docs/03, sección 1).
/// Los repositorios nunca lanzan excepciones hacia `domain`. Dart puro.
sealed class Resultado<T> {
  const Resultado();

  /// Resuelve el resultado en un único valor según el caso.
  R when<R>({
    required R Function(T valor) exito,
    required R Function(Failure failure) fallo,
  }) => switch (this) {
    Exito<T>(:final valor) => exito(valor),
    Fallo<T>(:final failure) => fallo(failure),
  };
}

final class Exito<T> extends Resultado<T> {
  const Exito(this.valor);

  final T valor;
}

final class Fallo<T> extends Resultado<T> {
  const Fallo(this.failure);

  final Failure failure;
}
