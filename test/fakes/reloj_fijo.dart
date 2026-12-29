import 'package:smart_tourism_ar/core/domain/puertos/reloj.dart';

/// Reloj controlable para pruebas; siempre en UTC.
final class RelojFijo implements Reloj {
  RelojFijo([DateTime? inicial])
    : _ahora = inicial ?? DateTime.utc(2026, 11, 26, 12);

  DateTime _ahora;

  @override
  DateTime ahoraUtc() => _ahora;

  void avanzar(Duration duracion) => _ahora = _ahora.add(duracion);

  /// Fija el instante (también hacia atrás, p. ej. un cambio de hora del reloj).
  void fijar(DateTime instanteUtc) => _ahora = instanteUtc;
}
