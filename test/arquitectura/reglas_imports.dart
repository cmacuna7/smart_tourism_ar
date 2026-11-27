// Reglas de dependencias entre capas (plan de arquitectura, sección 7.2).
// Dart puro: solo analiza texto, sin depender de Flutter.

const String _paquetePropio = 'package:smart_tourism_ar/';

/// Plugins de plataforma o integración que `domain` y `presentation` (salvo
/// `adaptadores/`) no pueden importar.
const List<String> _paquetesIntegracion = [
  'package:firebase_',
  'package:cloud_firestore/',
  'package:sqflite',
  'package:dio/',
  'package:tflite_flutter/',
  'package:camera',
  'package:geolocator',
  'package:permission_handler/',
  'package:connectivity_plus/',
  'package:sensors_plus/',
  'package:uuid/',
  'package:flutter_map',
  'package:flutter_tts/',
  'package:latlong2/',
  'package:http/',
  'package:shared_preferences',
  'package:path_provider',
  'package:arcore_flutter_plus/',
  'package:ar_flutter_plugin',
];

const List<String> _paquetesRiverpod = [
  'package:flutter_riverpod/',
  'package:riverpod/',
];

/// Dependencias de UI y navegación, además prohibidas en `domain`.
const List<String> _paquetesUi = [
  'package:flutter/',
  'package:go_router/',
  'dart:ui',
];

final RegExp _patronImport = RegExp(
  r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''',
  multiLine: true,
);

final RegExp _patronFeature = RegExp(r'^lib/features/([^/]+)/');

const List<String> _capasUiTonta = [
  '/presentation/atoms/',
  '/presentation/molecules/',
  '/presentation/organisms/',
  '/presentation/templates/',
];

/// Devuelve las violaciones de [contenido], el código fuente del archivo
/// [rutaArchivo] (relativa a la raíz, con `/`, p. ej. `lib/core/errors/a.dart`).
List<String> detectarViolaciones(String rutaArchivo, String contenido) {
  final violaciones = <String>[];
  for (final coincidencia in _patronImport.allMatches(contenido)) {
    final uri = coincidencia.group(1)!;
    final destino = _normalizarDestino(rutaArchivo, uri);
    final motivo = _motivoProhibicion(rutaArchivo, destino);
    if (motivo != null) {
      violaciones.add('$rutaArchivo importa $uri: $motivo');
    }
  }
  return violaciones;
}

/// Convierte imports de paquete propio y relativos a rutas `lib/...`.
String _normalizarDestino(String origen, String uri) {
  if (uri.startsWith(_paquetePropio)) {
    return 'lib/${uri.substring(_paquetePropio.length)}';
  }
  if (!uri.contains(':')) {
    return Uri.parse(origen).resolve(uri).path;
  }
  return uri;
}

String? _motivoProhibicion(String origen, String destino) {
  return _reglaDominio(origen, destino) ??
      _reglaData(origen, destino) ??
      _reglaPresentation(origen, destino) ??
      _reglaUiTonta(origen, destino) ??
      _reglaEntreFeatures(origen, destino) ??
      _reglaApp(origen, destino);
}

bool _empiezaConAlguno(String texto, List<String> prefijos) =>
    prefijos.any(texto.startsWith);

bool _esDominio(String origen) =>
    origen.contains('/domain/') || origen.startsWith('lib/core/errors/');

String? _reglaDominio(String origen, String destino) {
  if (!_esDominio(origen)) return null;
  if (_empiezaConAlguno(destino, _paquetesIntegracion) ||
      _empiezaConAlguno(destino, _paquetesRiverpod) ||
      _empiezaConAlguno(destino, _paquetesUi)) {
    return 'domain debe ser Dart puro (sin Flutter ni paquetes de plataforma)';
  }
  if (destino.contains('/data/') || destino.contains('/presentation/')) {
    return 'domain no puede depender de data ni de presentation';
  }
  return null;
}

String? _reglaData(String origen, String destino) {
  if (!origen.contains('/data/')) return null;
  if (destino.contains('/presentation/')) {
    return 'data no puede depender de presentation';
  }
  if (_empiezaConAlguno(destino, _paquetesRiverpod)) {
    return 'data no conoce Riverpod';
  }
  if (destino.startsWith('lib/app/')) return 'data no puede depender de app';
  return null;
}

String? _reglaPresentation(String origen, String destino) {
  if (!origen.contains('/presentation/')) return null;
  if (destino.contains('/data/')) return 'presentation no puede importar data';
  final esAdaptador = origen.contains('/presentation/adaptadores/');
  if (!esAdaptador && _empiezaConAlguno(destino, _paquetesIntegracion)) {
    return 'solo presentation/adaptadores/ puede importar plugins';
  }
  return null;
}

String? _reglaUiTonta(String origen, String destino) {
  final esUiTonta =
      origen.startsWith('lib/core/ui/') || _capasUiTonta.any(origen.contains);
  if (!esUiTonta) return null;
  if (_empiezaConAlguno(destino, _paquetesRiverpod) ||
      destino.contains('/usecases/') ||
      destino.contains('/viewmodels/')) {
    return 'atoms/molecules/organisms/templates no usan Riverpod, '
        'UseCases ni ViewModels';
  }
  return null;
}

String? _reglaEntreFeatures(String origen, String destino) {
  final featureOrigen = _patronFeature.firstMatch(origen)?.group(1);
  final featureDestino = _patronFeature.firstMatch(destino)?.group(1);
  if (featureOrigen == null ||
      featureDestino == null ||
      featureOrigen == featureDestino) {
    return null;
  }
  final prefijo = 'lib/features/$featureDestino/';
  final resto = destino.substring(prefijo.length);
  if (resto.startsWith('data/')) {
    return 'no se importa data de otra feature';
  }
  final esApiDi =
      resto.startsWith('presentation/viewmodels/') &&
      resto.endsWith('_dependencias.dart');
  if (resto.startsWith('presentation/') && !esApiDi) {
    return 'de otra feature solo se importa domain o *_dependencias.dart';
  }
  return null;
}

String? _reglaApp(String origen, String destino) {
  if (!origen.startsWith('lib/app/') || origen.startsWith('lib/app/di/')) {
    return null;
  }
  if (destino.contains('/data/')) {
    return 'solo app/di/ puede importar data';
  }
  return null;
}
