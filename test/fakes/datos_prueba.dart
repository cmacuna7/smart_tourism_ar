import 'dart:typed_data';

import 'package:smart_tourism_ar/core/domain/value_objects/coordenada.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/contenido_ar.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/imagen_atractivo.dart';
import 'package:smart_tourism_ar/features/auth/domain/entities/usuario.dart';
import 'package:smart_tourism_ar/features/favoritos/domain/entities/favorito.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/entities/reconocimiento.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/value_objects/fotograma_imagen.dart';
import 'package:smart_tourism_ar/features/rutas/domain/entities/ruta.dart';
import 'package:smart_tourism_ar/features/visitas/domain/entities/visita.dart';

/// Instante base de las pruebas.
final DateTime kAhoraPrueba = DateTime.utc(2026, 11, 26, 12);

Usuario usuarioPrueba({
  String id = 'u1',
  RolUsuario rol = RolUsuario.turista,
}) => Usuario(
  id: id,
  nombre: 'Ana',
  correo: 'ana@correo.ec',
  rol: rol,
  fechaCreacionUtc: DateTime.utc(2026, 1, 2, 3, 4, 5, 6),
);

AtractivoTuristico atractivoPrueba({
  String id = 'atractivo_uno',
  String? etiquetaModelo,
  int version = 1,
  bool activo = true,
  String nombre = 'Atractivo Uno',
  DateTime? fecha,
  Coordenada ubicacion = const Coordenada(latitud: -0.2150, longitud: -78.5075),
  List<ImagenAtractivo>? imagenes,
}) => AtractivoTuristico(
  id: id,
  nombre: nombre,
  descripcionHistorica: 'Historia',
  descripcionCultural: 'Cultura',
  categoria: CategoriaAtractivo.sitioHistorico,
  ubicacion: ubicacion,
  direccion: 'Quito',
  imagenes:
      imagenes ??
      [
        ImagenAtractivo(
          orden: 0,
          rutaAsset: 'assets/imagenes/atractivos/$id.jpg',
        ),
        ImagenAtractivo(orden: 1, url: 'https://ejemplo.ec/$id.jpg'),
      ],
  contenidoAr: ContenidoAr(titulo: 'Panel', datosClave: ['Dato 1', 'Dato 2']),
  textoNarracion: 'Narración',
  etiquetaModelo: etiquetaModelo ?? id,
  idioma: 'es',
  activo: activo,
  version: version,
  fechaActualizacionUtc: fecha ?? DateTime.utc(2026, 11),
);

Visita visitaPrueba({
  String id = 'v1',
  String usuarioId = 'u1',
  String atractivoId = 'atractivo_uno',
  DateTime? fecha,
  String? reconocimientoId,
}) => Visita(
  id: id,
  usuarioId: usuarioId,
  atractivoId: atractivoId,
  fechaUtc: fecha ?? kAhoraPrueba,
  origen: reconocimientoId == null
      ? OrigenVisita.manual
      : OrigenVisita.reconocimiento,
  reconocimientoId: reconocimientoId,
);

Favorito favoritoPrueba({
  String usuarioId = 'u1',
  String atractivoId = 'atractivo_uno',
  DateTime? fecha,
}) => Favorito(
  usuarioId: usuarioId,
  atractivoId: atractivoId,
  fechaUtc: fecha ?? kAhoraPrueba,
);

Reconocimiento reconocimientoPrueba({
  String id = 'r1',
  String usuarioId = 'u1',
  String atractivoId = 'atractivo_uno',
  DateTime? fecha,
}) => Reconocimiento(
  id: id,
  usuarioId: usuarioId,
  atractivoId: atractivoId,
  etiqueta: atractivoId,
  confianza: 0.93,
  umbralAplicado: 0.8,
  versionModelo: '1.0.0',
  fechaUtc: fecha ?? kAhoraPrueba,
);

Ruta rutaPrueba({
  String id = 'ruta1',
  String atractivoId = 'atractivo_uno',
  PerfilRuta perfil = PerfilRuta.aPie,
}) => Ruta(
  id: id,
  usuarioId: 'u1',
  atractivoDestinoId: atractivoId,
  origen: const Coordenada(latitud: -0.22345, longitud: -78.51267),
  destino: const Coordenada(latitud: -0.2150, longitud: -78.5075),
  distanciaMetros: 1234,
  duracionSegundos: 900,
  perfil: perfil,
  geometria: const [
    Coordenada(latitud: -0.22345, longitud: -78.51267),
    Coordenada(latitud: -0.2150, longitud: -78.5075),
  ],
  fechaCalculoUtc: kAhoraPrueba,
);

FotogramaImagen fotogramaPrueba() => FotogramaImagen(
  bytes: Uint8List(4),
  ancho: 2,
  alto: 2,
  formato: FormatoPixel.nv21,
  rotacionGrados: 90,
);
