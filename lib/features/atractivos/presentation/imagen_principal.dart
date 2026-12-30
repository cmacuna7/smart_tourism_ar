import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/imagen_atractivo.dart';

/// Imagen principal para mostrar (la primera de la lista), o `null` si el
/// atractivo no tiene imágenes.
ImagenAtractivo? imagenPrincipal(AtractivoTuristico atractivo) =>
    atractivo.imagenes.isEmpty ? null : atractivo.imagenes.first;
