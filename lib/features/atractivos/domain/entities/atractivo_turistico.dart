import 'package:smart_tourism_ar/core/domain/value_objects/coordenada.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/contenido_ar.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/imagen_atractivo.dart';

enum CategoriaAtractivo { monumento, sitioHistorico, museo, naturaleza, otro }

/// Máximo de imágenes por atractivo (reglas de Firestore, docs/03 3.1).
const int kMaxImagenesAtractivo = 10;

/// Límites del documento (reglas de Firestore, docs/03 3.1); los comparten
/// las entidades, la validación explícita y los documentos remotos.
const int kMaxNombreAtractivo = 120;
const int kMaxTextoAtractivo = 5000;

/// Slug estable del atractivo.
final RegExp patronIdAtractivo = RegExp(r'^[a-z0-9_]{3,60}$');

/// Lugar, monumento o sitio histórico del catálogo (docs/03, sección 2).
/// No es `const` porque valida cadenas, listas y la fecha UTC.
final class AtractivoTuristico {
  AtractivoTuristico({
    required this.id,
    required this.nombre,
    required this.descripcionHistorica,
    required this.descripcionCultural,
    required this.categoria,
    required this.ubicacion,
    required this.imagenes,
    required this.textoNarracion,
    required this.idioma,
    required this.activo,
    required this.version,
    required this.fechaActualizacionUtc,
    this.direccion,
    this.contenidoAr,
    this.etiquetaModelo,
  }) : assert(
         patronIdAtractivo.hasMatch(id),
         'Id inválido: ^[a-z0-9_]{3,60}\$',
       ),
       assert(
         nombre.isNotEmpty && nombre.length <= kMaxNombreAtractivo,
         'El nombre debe tener entre 1 y $kMaxNombreAtractivo caracteres',
       ),
       assert(
         descripcionHistorica.isNotEmpty &&
             descripcionHistorica.length <= kMaxTextoAtractivo,
         'La descripción histórica debe tener entre 1 y $kMaxTextoAtractivo caracteres',
       ),
       assert(
         descripcionCultural.length <= kMaxTextoAtractivo,
         'Texto cultural largo',
       ),
       assert(
         textoNarracion.length <= kMaxTextoAtractivo,
         'Narración demasiado larga',
       ),
       assert(imagenes.length <= kMaxImagenesAtractivo, 'Demasiadas imágenes'),
       assert(version >= 1, 'La versión empieza en 1'),
       assert(fechaActualizacionUtc.isUtc, 'La fecha debe estar en UTC');

  /// Slug estable `^[a-z0-9_]{3,60}$`.
  final String id;
  final String nombre;
  final String descripcionHistorica;
  final String descripcionCultural;
  final CategoriaAtractivo categoria;
  final Coordenada ubicacion;
  final String? direccion;
  final List<ImagenAtractivo> imagenes;
  final ContenidoAr? contenidoAr;

  /// Vacío = sin narración.
  final String textoNarracion;

  /// Etiqueta del modelo TFLite; única; `null` si no está entrenado.
  final String? etiquetaModelo;

  /// `es` en el MVP (S-11).
  final String idioma;

  /// Baja lógica.
  final bool activo;

  /// Control optimista; empieza en 1.
  final int version;
  final DateTime fechaActualizacionUtc;
}
