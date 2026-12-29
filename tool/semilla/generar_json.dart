// Genera tool/semilla/atractivos.json a partir de la semilla de la app
// (lib/features/atractivos/data/semilla/atractivos_semilla.dart), que es la
// fuente única del contenido. Uso, desde la raíz del repositorio:
//
//   dart run tool/semilla/generar_json.dart
//
// Un test (test/consistencia/semilla_json_test.dart) falla si el JSON
// versionado difiere de lo que generaría este script, así que no pueden
// divergir en silencio.
import 'dart:convert';
import 'dart:io';

import 'package:smart_tourism_ar/core/data/bd/conversiones_sql.dart';
import 'package:smart_tourism_ar/features/atractivos/data/semilla/atractivos_semilla.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';

/// Ruta del JSON consumido por `sembrar.js`.
const String kRutaJsonSemilla = 'tool/semilla/atractivos.json';

/// Documento de Firestore sin los campos que fija el servidor o el script
/// (`version`, `fechaActualizacionUtc`, `actualizadoPor`). Los opcionales
/// ausentes se omiten, igual que en el cliente.
Map<String, Object?> atractivoAJson(AtractivoTuristico a) => {
  'id': a.id,
  'nombre': a.nombre,
  'descripcionHistorica': a.descripcionHistorica,
  'descripcionCultural': a.descripcionCultural,
  'categoria': enumASql(a.categoria),
  'latitud': a.ubicacion.latitud,
  'longitud': a.ubicacion.longitud,
  'direccion': ?a.direccion,
  'imagenes': [
    for (final i in a.imagenes)
      {'orden': i.orden, 'rutaAsset': ?i.rutaAsset, 'url': ?i.url},
  ],
  if (a.contenidoAr case final ar?)
    'contenidoAr': {
      'titulo': ar.titulo,
      'datosClave': ar.datosClave,
      'modelo3dUrl': ?ar.modelo3dUrl,
    },
  'textoNarracion': a.textoNarracion,
  'etiquetaModelo': ?a.etiquetaModelo,
  'idioma': a.idioma,
  'activo': a.activo,
};

/// Contenido completo del JSON de la semilla (con salto de línea final).
String generarJsonSemilla() {
  const codificador = JsonEncoder.withIndent('  ');
  final lista = atractivosSemilla.map(atractivoAJson).toList();
  return '${codificador.convert(lista)}\n';
}

void main() {
  File(kRutaJsonSemilla).writeAsStringSync(generarJsonSemilla());
  stdout.writeln('Escrito $kRutaJsonSemilla (${atractivosSemilla.length})');
}
