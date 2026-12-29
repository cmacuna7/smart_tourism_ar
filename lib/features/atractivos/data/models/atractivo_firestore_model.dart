import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:smart_tourism_ar/core/data/bd/conversiones_sql.dart';
import 'package:smart_tourism_ar/core/data/firebase/conversiones_firestore.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/coordenada.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/contenido_ar.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/imagen_atractivo.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/validaciones/validar_atractivo.dart';

/// Idioma admitido por las reglas de Firestore (S-11).
const String _idiomaMvp = 'es';
const int _maxDireccion = 200;
const int _maxEtiquetaModelo = 64;
const int _maxTituloAr = 120;

/// Mapeo `AtractivoTuristico` a documentos de Firestore (docs/03, sección 3.1).
///
/// Los documentos remotos no son de fiar: [deDocumento] valida cada campo y
/// reutiliza `validarAtractivo` antes de construir la entidad (cuyos `assert`
/// no existen en release). Las excepciones son `FormatException` con solo los
/// nombres de campo, nunca los valores.
abstract final class AtractivoFirestoreModel {
  static AtractivoTuristico deDocumento(String id, Map<String, Object?> d) {
    final imagenes = _imagenes(d['imagenes']);
    final errores = validarAtractivo(
      CandidatoAtractivo(
        id: id,
        nombre: d.texto('nombre'),
        descripcionHistorica: d.texto('descripcionHistorica'),
        descripcionCultural: d.texto('descripcionCultural'),
        textoNarracion: d.texto('textoNarracion'),
        imagenes: [
          for (final i in imagenes)
            (orden: i.orden, rutaAsset: i.rutaAsset, url: i.url),
        ],
        latitud: d.real('latitud'),
        longitud: d.real('longitud'),
      ),
    );
    if (errores.isNotEmpty) {
      throw FormatException('Atractivo inválido: ${errores.keys.join(', ')}');
    }
    return _construir(id, d, imagenes);
  }

  static AtractivoTuristico _construir(
    String id,
    Map<String, Object?> d,
    List<ImagenAtractivo> imagenes,
  ) {
    final version = d.entero('version');
    final direccion = d.textoOpcional('direccion');
    final etiqueta = d.textoOpcional('etiquetaModelo');
    final idioma = d.texto('idioma');
    final fecha = d.fechaTimestamp('fechaActualizacionUtc');
    final invalido =
        version < 1 ||
        idioma != _idiomaMvp ||
        (direccion?.length ?? 0) > _maxDireccion ||
        (etiqueta?.length ?? 0) > _maxEtiquetaModelo;
    if (invalido) throw const FormatException('Atractivo inválido: metadatos');
    return AtractivoTuristico(
      id: id,
      nombre: d.texto('nombre'),
      descripcionHistorica: d.texto('descripcionHistorica'),
      descripcionCultural: d.texto('descripcionCultural'),
      categoria: enumDeSql(CategoriaAtractivo.values, d.texto('categoria')),
      ubicacion: Coordenada(
        latitud: d.real('latitud'),
        longitud: d.real('longitud'),
      ),
      direccion: direccion,
      imagenes: imagenes,
      contenidoAr: _contenidoAr(d['contenidoAr']),
      textoNarracion: d.texto('textoNarracion'),
      etiquetaModelo: etiqueta,
      idioma: idioma,
      activo: _booleano(d, 'activo'),
      version: version,
      fechaActualizacionUtc: fecha,
    );
  }

  /// `FilaSql.booleano` espera 0 o 1 (SQLite); Firestore guarda `bool`.
  static bool _booleano(Map<String, Object?> d, String campo) {
    final valor = d[campo];
    if (valor is! bool) {
      throw FormatException('Campo "$campo" ausente o no es booleano');
    }
    return valor;
  }

  static List<ImagenAtractivo> _imagenes(Object? bruto) {
    if (bruto == null) return const [];
    if (bruto is! List<Object?>) {
      throw const FormatException('Campo "imagenes" de tipo inválido');
    }
    return [for (final item in bruto) _imagen(item)];
  }

  static ImagenAtractivo _imagen(Object? bruto) {
    if (bruto is! Map<String, Object?>) {
      throw const FormatException('Imagen de tipo inválido');
    }
    final url = bruto.textoOpcional('url');
    final asset = bruto.textoOpcional('rutaAsset');
    if (url == null && asset == null) {
      throw const FormatException('Imagen sin origen');
    }
    if (url != null && !url.startsWith('https://')) {
      throw const FormatException('Imagen con URL no https');
    }
    return ImagenAtractivo(
      orden: bruto.entero('orden'),
      rutaAsset: asset,
      url: url,
    );
  }

  static ContenidoAr? _contenidoAr(Object? bruto) {
    if (bruto == null) return null;
    if (bruto is! Map<String, Object?>) {
      throw const FormatException('Campo "contenidoAr" de tipo inválido');
    }
    final titulo = bruto.texto('titulo');
    final datos = _datosClave(bruto['datosClave']);
    final modelo = bruto.textoOpcional('modelo3dUrl');
    final invalido =
        titulo.isEmpty ||
        titulo.length > _maxTituloAr ||
        (modelo != null && !modelo.startsWith('https://'));
    if (invalido) throw const FormatException('Contenido AR inválido');
    return ContenidoAr(titulo: titulo, datosClave: datos, modelo3dUrl: modelo);
  }

  static List<String> _datosClave(Object? bruto) {
    if (bruto is! List<Object?>) {
      throw const FormatException('Campo "datosClave" de tipo inválido');
    }
    final datos = [
      for (final dato in bruto)
        if (dato is String)
          dato
        else
          throw const FormatException('Dato clave de tipo inválido'),
    ];
    final invalido =
        datos.length > kMaxDatosClaveAr ||
        datos.any((d) => d.length > kMaxCaracteresDatoClaveAr);
    if (invalido) throw const FormatException('Datos clave fuera de rango');
    return datos;
  }

  /// Documento para escribir (administración, RF-09). La fecha la fija el
  /// servidor (`serverTimestamp`) y `version` la decide quien escribe
  /// (control optimista). Los opcionales ausentes se omiten, no van `null`.
  static Map<String, Object?> aDocumento(
    AtractivoTuristico a, {
    required int version,
    required String actualizadoPor,
  }) => {
    'nombre': a.nombre,
    'descripcionHistorica': a.descripcionHistorica,
    'descripcionCultural': a.descripcionCultural,
    'categoria': enumASql(a.categoria),
    'latitud': a.ubicacion.latitud,
    'longitud': a.ubicacion.longitud,
    if (a.direccion != null) 'direccion': a.direccion,
    'imagenes': [
      for (final i in a.imagenes)
        {
          'orden': i.orden,
          if (i.rutaAsset != null) 'rutaAsset': i.rutaAsset,
          if (i.url != null) 'url': i.url,
        },
    ],
    if (a.contenidoAr != null)
      'contenidoAr': {
        'titulo': a.contenidoAr!.titulo,
        'datosClave': a.contenidoAr!.datosClave,
        if (a.contenidoAr!.modelo3dUrl != null)
          'modelo3dUrl': a.contenidoAr!.modelo3dUrl,
      },
    'textoNarracion': a.textoNarracion,
    if (a.etiquetaModelo != null) 'etiquetaModelo': a.etiquetaModelo,
    'idioma': a.idioma,
    'activo': a.activo,
    'version': version,
    'fechaActualizacionUtc': FieldValue.serverTimestamp(),
    'actualizadoPor': actualizadoPor,
  };
}
