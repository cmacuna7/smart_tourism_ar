/// Fuente de tiempo inyectable; siempre en UTC (docs/03, sección 6.8).
abstract class Reloj {
  DateTime ahoraUtc();
}
