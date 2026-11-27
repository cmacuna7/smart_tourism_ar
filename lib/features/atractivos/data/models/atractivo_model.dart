import 'package:smart_tourism_ar/core/data/bd/conversiones_sql.dart';
import 'package:smart_tourism_ar/core/data/bd/fechas_sqlite.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/coordenada.dart';
import 'package:smart_tourism_ar/features/atractivos/data/models/contenido_ar_model.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/imagen_atractivo.dart';

/// Mapeo `AtractivoTuristico` a las tablas `atractivo` y `atractivo_imagen`.
abstract final class AtractivoModel {
  static Map<String, Object?> aMap(
    AtractivoTuristico a, {
    required DateTime sincronizadoUtc,
  }) => {
    TablaAtractivo.id: a.id,
    TablaAtractivo.nombre: a.nombre,
    TablaAtractivo.descripcionHistorica: a.descripcionHistorica,
    TablaAtractivo.descripcionCultural: a.descripcionCultural,
    TablaAtractivo.categoria: enumASql(a.categoria),
    TablaAtractivo.latitud: a.ubicacion.latitud,
    TablaAtractivo.longitud: a.ubicacion.longitud,
    TablaAtractivo.direccion: a.direccion,
    TablaAtractivo.contenidoAr: ContenidoArModel.aJson(a.contenidoAr),
    TablaAtractivo.textoNarracion: a.textoNarracion,
    TablaAtractivo.etiquetaModelo: a.etiquetaModelo,
    TablaAtractivo.idioma: a.idioma,
    TablaAtractivo.activo: a.activo ? 1 : 0,
    TablaAtractivo.version: a.version,
    TablaAtractivo.fechaActualizacionUtc: fechaASql(a.fechaActualizacionUtc),
    TablaAtractivo.fechaSincronizacionUtc: fechaASql(sincronizadoUtc),
  };

  /// Una fila por imagen, lista para insertar en `atractivo_imagen`.
  static List<Map<String, Object?>> imagenesAMaps(AtractivoTuristico a) => [
    for (final imagen in a.imagenes)
      {
        TablaAtractivoImagen.atractivoId: a.id,
        TablaAtractivoImagen.orden: imagen.orden,
        TablaAtractivoImagen.rutaAsset: imagen.rutaAsset,
        TablaAtractivoImagen.url: imagen.url,
      },
  ];

  /// [imagenes] debe venir ordenada por `orden`.
  static AtractivoTuristico deMap(
    Map<String, Object?> fila,
    List<Map<String, Object?>> imagenes,
  ) {
    return AtractivoTuristico(
      id: fila.texto(TablaAtractivo.id),
      nombre: fila.texto(TablaAtractivo.nombre),
      descripcionHistorica: fila.texto(TablaAtractivo.descripcionHistorica),
      descripcionCultural: fila.texto(TablaAtractivo.descripcionCultural),
      categoria: enumDeSql(
        CategoriaAtractivo.values,
        fila.texto(TablaAtractivo.categoria),
      ),
      ubicacion: Coordenada(
        latitud: fila.real(TablaAtractivo.latitud),
        longitud: fila.real(TablaAtractivo.longitud),
      ),
      direccion: fila.textoOpcional(TablaAtractivo.direccion),
      imagenes: imagenes.map(_imagenDeMap).toList(),
      contenidoAr: ContenidoArModel.deJson(
        fila.textoOpcional(TablaAtractivo.contenidoAr),
      ),
      textoNarracion: fila.texto(TablaAtractivo.textoNarracion),
      etiquetaModelo: fila.textoOpcional(TablaAtractivo.etiquetaModelo),
      idioma: fila.texto(TablaAtractivo.idioma),
      activo: fila.booleano(TablaAtractivo.activo),
      version: fila.entero(TablaAtractivo.version),
      fechaActualizacionUtc: fila.fecha(TablaAtractivo.fechaActualizacionUtc),
    );
  }

  static ImagenAtractivo _imagenDeMap(Map<String, Object?> fila) {
    return ImagenAtractivo(
      orden: fila.entero(TablaAtractivoImagen.orden),
      rutaAsset: fila.textoOpcional(TablaAtractivoImagen.rutaAsset),
      url: fila.textoOpcional(TablaAtractivoImagen.url),
    );
  }
}
