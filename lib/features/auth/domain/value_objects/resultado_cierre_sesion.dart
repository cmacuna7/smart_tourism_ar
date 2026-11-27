/// Resultado de intentar cerrar sesión (docs/03, sección 6.8; plan 5.4).
sealed class ResultadoCierreSesion {
  const ResultadoCierreSesion();
}

final class SesionCerrada extends ResultadoCierreSesion {
  const SesionCerrada();
}

/// Quedan operaciones sin sincronizar: la UI ofrece cancelar o descartarlas.
final class HayPendientes extends ResultadoCierreSesion {
  const HayPendientes(this.cantidad);

  final int cantidad;
}
