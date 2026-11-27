/// Cambios aplicados a la caché tras refrescar el catálogo.
final class ResumenRefresco {
  const ResumenRefresco({
    required this.nuevos,
    required this.actualizados,
    required this.desactivados,
  });

  final int nuevos;
  final int actualizados;
  final int desactivados;
}
