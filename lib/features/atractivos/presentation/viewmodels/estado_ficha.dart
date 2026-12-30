import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';

/// Estado inmutable de la ficha de un atractivo.
sealed class EstadoFicha {
  const EstadoFicha();
}

final class FichaCargando extends EstadoFicha {
  const FichaCargando();
}

final class FichaLista extends EstadoFicha {
  const FichaLista(this.atractivo);

  final AtractivoTuristico atractivo;
}

/// Id inexistente, mal formado o dado de baja. Sin detalles internos.
final class FichaNoEncontrada extends EstadoFicha {
  const FichaNoEncontrada();
}

/// Falló la lectura local; se puede reintentar.
final class FichaConError extends EstadoFicha {
  const FichaConError();
}
