import 'dart:developer' as developer;

/// Claves que nunca deben llegar a un log (RNF-11). Se comparan por nombre
/// normalizado ([normalizarClave]: minúsculas, sin `_`, `-` ni tildes/eñes):
/// se redacta si el nombre CONTIENE alguno de [kFragmentosSensibles] o es
/// exactamente alguno de [kClavesSensibles] (nombres cortos que, como
/// fragmento, darían falsos positivos).
const Set<String> kFragmentosSensibles = {
  'token',
  'correo',
  'mail',
  'contras',
  'password',
  'latitud',
  'longitud',
  'coordenada',
  'geometria',
  'payload',
  'usuarioid',
  'origen',
};

const Set<String> kClavesSensibles = {'lat', 'lon', 'lng', 'uid', 'nombre'};

const String kValorRedactado = '***';

/// Minúsculas y sin `_`, `-` ni tildes; `ñ` pasa a `n` (`contraseña`).
String normalizarClave(String clave) {
  const equivalencias = {
    'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u', 'ñ': 'n', //
  };
  final minuscula = clave.toLowerCase().replaceAll('_', '').replaceAll('-', '');
  return minuscula.split('').map((c) => equivalencias[c] ?? c).join();
}

bool esClaveSensible(String clave) {
  final normalizada = normalizarClave(clave);
  return kClavesSensibles.contains(normalizada) ||
      kFragmentosSensibles.any(normalizada.contains);
}

/// Logger estructurado mínimo sobre `dart:developer` (sin dependencias).
/// Registra un evento con campos técnicos (código de error, feature,
/// duración); nunca datos personales ni mensajes de excepción del SDK.
abstract final class Registro {
  /// Sumidero sustituible en pruebas.
  static void Function(String mensaje, {required int nivel, String nombre})
  sumidero = _enviarADeveloper;

  static void info(String evento, {Map<String, Object?> campos = const {}}) =>
      _emitir(_nivelInfo, evento, campos);

  static void aviso(String evento, {Map<String, Object?> campos = const {}}) =>
      _emitir(_nivelAviso, evento, campos);

  static void error(String evento, {Map<String, Object?> campos = const {}}) =>
      _emitir(_nivelError, evento, campos);

  /// Campos con las claves sensibles redactadas (expuesto para pruebas). Recorre
  /// cualquier `Map` e `Iterable` anidado.
  static Map<String, Object?> redactar(Map<String, Object?> campos) => {
    for (final e in campos.entries) e.key: _redactarEntrada(e.key, e.value),
  };

  static Object? _redactarEntrada(String clave, Object? valor) =>
      esClaveSensible(clave) ? kValorRedactado : _redactarValor(valor);

  static Object? _redactarValor(Object? valor) => switch (valor) {
    final Map<Object?, Object?> mapa => {
      for (final e in mapa.entries)
        e.key: _redactarEntrada('${e.key}', e.value),
    },
    final Iterable<Object?> coleccion => coleccion.map(_redactarValor).toList(),
    _ => valor,
  };

  static const int _nivelInfo = 800;
  static const int _nivelAviso = 900;
  static const int _nivelError = 1000;
  static const String _nombre = 'smart_tourism_ar';

  static void _emitir(int nivel, String evento, Map<String, Object?> campos) {
    final seguros = redactar(campos);
    sumidero('$evento $seguros', nivel: nivel, nombre: _nombre);
  }

  static void _enviarADeveloper(
    String mensaje, {
    required int nivel,
    String nombre = _nombre,
  }) => developer.log(mensaje, level: nivel, name: nombre);
}
