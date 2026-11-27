/// Página de resultados con cursor opaco (docs/03, sección 1).
final class Pagina<T> {
  const Pagina({required this.elementos, this.cursorSiguiente});

  final List<T> elementos;

  /// `null` indica que no hay más elementos.
  final String? cursorSiguiente;
}
