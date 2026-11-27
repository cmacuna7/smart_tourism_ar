import 'dart:convert';

import 'package:smart_tourism_ar/features/atractivos/domain/entities/contenido_ar.dart';

/// Serialización JSON de `ContenidoAr` (columna `contenido_ar`). SQLite no
/// valida JSON (no se usa JSON1), así que se valida aquí.
abstract final class ContenidoArModel {
  static const String _titulo = 'titulo';
  static const String _datosClave = 'datosClave';
  static const String _modelo3dUrl = 'modelo3dUrl';

  static String? aJson(ContenidoAr? contenido) {
    if (contenido == null) return null;
    return jsonEncode({
      _titulo: contenido.titulo,
      _datosClave: contenido.datosClave,
      if (contenido.modelo3dUrl != null) _modelo3dUrl: contenido.modelo3dUrl,
    });
  }

  /// Lanza `FormatException` si el JSON no tiene la forma esperada.
  static ContenidoAr? deJson(String? texto) {
    if (texto == null) return null;
    final json = jsonDecode(texto);
    if (json is! Map<String, Object?>) {
      throw FormatException('contenido_ar no es un objeto JSON', texto);
    }
    final titulo = json[_titulo];
    final datos = json[_datosClave];
    final modelo = json[_modelo3dUrl];
    if (titulo is! String || datos is! List<Object?> || modelo is! String?) {
      throw FormatException('contenido_ar con campos inválidos', texto);
    }
    return ContenidoAr(
      titulo: titulo,
      datosClave: datos.map((dato) => dato as String).toList(),
      modelo3dUrl: modelo,
    );
  }
}
