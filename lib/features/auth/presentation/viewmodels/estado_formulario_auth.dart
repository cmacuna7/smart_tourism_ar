import 'package:flutter/foundation.dart';

/// Estado inmutable de un formulario de acceso (inicio de sesión o registro).
@immutable
final class EstadoFormularioAuth {
  const EstadoFormularioAuth({this.enviando = false, this.mensajeError});

  final bool enviando;

  /// Texto apto para el usuario; `null` si no hay error.
  final String? mensajeError;

  @override
  bool operator ==(Object other) =>
      other is EstadoFormularioAuth &&
      other.enviando == enviando &&
      other.mensajeError == mensajeError;

  @override
  int get hashCode => Object.hash(enviando, mensajeError);
}
