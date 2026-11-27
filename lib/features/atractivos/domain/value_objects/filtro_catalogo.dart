import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';

/// Criterios de búsqueda del catálogo local.
final class FiltroCatalogo {
  const FiltroCatalogo({this.texto, this.categoria, this.soloActivos = true});

  /// Coincidencia en el nombre, sin distinguir mayúsculas.
  final String? texto;

  /// Posterior al MVP.
  final CategoriaAtractivo? categoria;
  final bool soloActivos;
}
