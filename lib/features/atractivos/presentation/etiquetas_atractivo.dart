import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';

/// Texto de una categoría para mostrar al usuario.
String etiquetaCategoria(CategoriaAtractivo categoria) => switch (categoria) {
  CategoriaAtractivo.monumento => kCategoriaMonumento,
  CategoriaAtractivo.sitioHistorico => kCategoriaSitioHistorico,
  CategoriaAtractivo.museo => kCategoriaMuseo,
  CategoriaAtractivo.naturaleza => kCategoriaNaturaleza,
  CategoriaAtractivo.otro => kCategoriaOtro,
};
