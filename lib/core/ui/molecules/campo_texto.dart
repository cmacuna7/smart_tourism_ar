import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Molécula: campo de formulario con etiqueta, validación y autofill.
/// Con [habilitado] en `false` queda de solo lectura (durante un envío).
class CampoTexto extends StatelessWidget {
  const CampoTexto({
    required this.controlador,
    required this.etiqueta,
    this.validador,
    this.tipoTeclado,
    this.autofillHints,
    this.accionTeclado,
    this.alEnviar,
    this.capitalizacion = TextCapitalization.none,
    this.formateadores,
    this.ocultarTexto = false,
    this.esSecreto = false,
    this.alCambiar,
    this.claveCampo,
    this.sufijo,
    this.habilitado = true,
    super.key,
  });

  final TextEditingController controlador;
  final String etiqueta;
  final String? Function(String? valor)? validador;
  final TextInputType? tipoTeclado;
  final Iterable<String>? autofillHints;
  final TextInputAction? accionTeclado;
  final VoidCallback? alEnviar;
  final TextCapitalization capitalizacion;
  final List<TextInputFormatter>? formateadores;
  final bool ocultarTexto;

  /// Dato secreto (contraseña): sin sugerencias, autocorrección ni
  /// aprendizaje del teclado, esté o no visible el texto.
  final bool esSecreto;
  final ValueChanged<String>? alCambiar;

  /// Permite revalidar este campo desde fuera (p. ej. la confirmación).
  final GlobalKey<FormFieldState<String>>? claveCampo;
  final Widget? sufijo;
  final bool habilitado;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      key: claveCampo,
      controller: controlador,
      readOnly: !habilitado,
      obscureText: ocultarTexto,
      keyboardType: tipoTeclado,
      textInputAction: accionTeclado,
      textCapitalization: capitalizacion,
      inputFormatters: formateadores,
      autofillHints: autofillHints,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      validator: validador,
      onFieldSubmitted: alEnviar == null ? null : (_) => alEnviar!(),
      onChanged: alCambiar,
      enableSuggestions: !esSecreto,
      autocorrect: !esSecreto,
      enableIMEPersonalizedLearning: !esSecreto,
      decoration: InputDecoration(labelText: etiqueta, suffixIcon: sufijo),
    );
  }
}
