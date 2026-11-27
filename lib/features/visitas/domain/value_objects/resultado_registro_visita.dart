import 'package:smart_tourism_ar/features/visitas/domain/entities/visita.dart';

/// Ventana sin duplicar visitas al mismo atractivo (S-03).
const Duration kVentanaVisitaDuplicada = Duration(hours: 24);

sealed class ResultadoRegistroVisita {
  const ResultadoRegistroVisita(this.visita);

  final Visita visita;
}

final class VisitaRegistrada extends ResultadoRegistroVisita {
  const VisitaRegistrada(super.visita);
}

/// Ya existía una visita dentro de la ventana; `visita` es esa visita previa.
final class YaRegistradaRecientemente extends ResultadoRegistroVisita {
  const YaRegistradaRecientemente(super.visita);
}
