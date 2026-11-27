import 'package:smart_tourism_ar/core/utils/validadores.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';

/// Imagen tal como llega, antes de construir `ImagenAtractivo`.
typedef ImagenCandidata = ({int orden, String? rutaAsset, String? url});

/// Datos de un atractivo en bruto (formulario de administración o documento
/// remoto) para validarlos sin construir la entidad, cuyos `assert` solo
/// existen en desarrollo. Dart puro.
final class CandidatoAtractivo {
  const CandidatoAtractivo({
    required this.id,
    required this.nombre,
    required this.descripcionHistorica,
    required this.descripcionCultural,
    required this.textoNarracion,
    required this.imagenes,
    required this.latitud,
    required this.longitud,
  });

  factory CandidatoAtractivo.deEntidad(AtractivoTuristico a) =>
      CandidatoAtractivo(
        id: a.id,
        nombre: a.nombre,
        descripcionHistorica: a.descripcionHistorica,
        descripcionCultural: a.descripcionCultural,
        textoNarracion: a.textoNarracion,
        imagenes: [
          for (final i in a.imagenes)
            (orden: i.orden, rutaAsset: i.rutaAsset, url: i.url),
        ],
        latitud: a.ubicacion.latitud,
        longitud: a.ubicacion.longitud,
      );

  final String id;
  final String nombre;
  final String descripcionHistorica;
  final String descripcionCultural;
  final String textoNarracion;
  final List<ImagenCandidata> imagenes;
  final double latitud;
  final double longitud;
}

/// Errores por campo (vacío si es válido), con las mismas reglas que los
/// `assert` de las entidades y las restricciones de la base. Punto de
/// reutilización para validar documentos remotos y omitir los inválidos (F2).
Map<String, String> validarAtractivo(CandidatoAtractivo datos) =>
    reunirErrores({
      'id': _validarId(datos.id),
      'nombre': _validarNombre(datos.nombre),
      'descripcionHistorica': _validarHistorica(datos.descripcionHistorica),
      'descripcionCultural': _validarTextoLargo(datos.descripcionCultural),
      'textoNarracion': _validarTextoLargo(datos.textoNarracion),
      'imagenes': _validarImagenes(datos.imagenes),
      'latitud': _validarGrados(datos.latitud, 90),
      'longitud': _validarGrados(datos.longitud, 180),
    });

String? _validarId(String id) => patronIdAtractivo.hasMatch(id)
    ? null
    : 'El id admite 3 a 60 caracteres: minúsculas, números y guion bajo';

String? _validarNombre(String nombre) {
  if (nombre.trim().isEmpty) return 'El nombre es obligatorio';
  if (nombre.length > kMaxNombreAtractivo) {
    return 'El nombre admite hasta $kMaxNombreAtractivo caracteres';
  }
  return null;
}

String? _validarHistorica(String texto) {
  if (texto.trim().isEmpty) return 'La descripción histórica es obligatoria';
  return _validarTextoLargo(texto);
}

String? _validarTextoLargo(String texto) => texto.length > kMaxTextoAtractivo
    ? 'Admite hasta $kMaxTextoAtractivo caracteres'
    : null;

String? _validarGrados(double valor, double maximo) =>
    valor.isFinite && valor.abs() <= maximo
    ? null
    : 'Debe estar entre -${maximo.toInt()} y ${maximo.toInt()}';

String? _validarImagenes(List<ImagenCandidata> imagenes) {
  if (imagenes.length > kMaxImagenesAtractivo) {
    return 'Se admiten hasta $kMaxImagenesAtractivo imágenes';
  }
  if (imagenes.any((i) => i.orden < 0)) {
    return 'El orden de las imágenes no puede ser negativo';
  }
  if (imagenes.map((i) => i.orden).toSet().length != imagenes.length) {
    return 'El orden de las imágenes no puede repetirse';
  }
  if (!imagenes.every(_imagenValida)) {
    return 'Cada imagen necesita una ruta de asset o una URL https';
  }
  return null;
}

bool _imagenValida(ImagenCandidata imagen) {
  final asset = imagen.rutaAsset;
  final url = imagen.url;
  final assetValido = asset != null && asset.trim().isNotEmpty;
  final urlValida = url != null && _esUrlHttps(url);
  if (url != null && !urlValida) return false;
  if (asset != null && !assetValido) return false;
  return assetValido || urlValida;
}

bool _esUrlHttps(String url) =>
    url.startsWith('https://') && url.length > 'https://'.length;
