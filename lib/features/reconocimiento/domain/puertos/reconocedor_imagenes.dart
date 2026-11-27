import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/value_objects/fotograma_imagen.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/value_objects/prediccion_imagen.dart';

/// Puerto de inferencia; la implementación `ReconocedorTflite` vive en `data`.
abstract class ReconocedorImagenes {
  String get versionModelo;

  /// `ModeloNoDisponibleFailure` si falla la carga del modelo o etiquetas.
  Future<Resultado<void>> inicializar();

  Future<Resultado<PrediccionImagen>> clasificar(FotogramaImagen fotograma);

  Future<void> liberar();
}
