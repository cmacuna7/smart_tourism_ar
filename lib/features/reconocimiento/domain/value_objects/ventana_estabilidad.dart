/// Candidato actual y fotogramas consecutivos que lo respaldan. Inmutable; la
/// conserva el ViewModel entre fotogramas.
final class VentanaEstabilidad {
  const VentanaEstabilidad({this.etiqueta, this.consecutivos = 0})
    : assert(consecutivos >= 0, 'Los consecutivos no pueden ser negativos');

  final String? etiqueta;
  final int consecutivos;
}
