import 'package:flutter/material.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/ui/molecules/campo_texto.dart';

/// Molécula: campo de contraseña con botón para mostrar u ocultar el texto
/// (área táctil de 48 dp con etiqueta accesible).
class CampoContrasena extends StatefulWidget {
  const CampoContrasena({
    required this.controlador,
    required this.etiqueta,
    required this.autofillHints,
    this.validador,
    this.accionTeclado,
    this.alEnviar,
    this.habilitado = true,
    this.alCambiar,
    this.claveCampo,
    super.key,
  });

  final TextEditingController controlador;
  final String etiqueta;
  final Iterable<String> autofillHints;
  final String? Function(String? valor)? validador;
  final TextInputAction? accionTeclado;
  final VoidCallback? alEnviar;
  final bool habilitado;
  final ValueChanged<String>? alCambiar;
  final GlobalKey<FormFieldState<String>>? claveCampo;

  @override
  State<CampoContrasena> createState() => _CampoContrasenaState();
}

class _CampoContrasenaState extends State<CampoContrasena> {
  bool _oculta = true;

  /// Al enviar (el campo pasa a solo lectura) la contraseña vuelve a ocultarse.
  @override
  void didUpdateWidget(CampoContrasena anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.habilitado && !widget.habilitado) _oculta = true;
  }

  @override
  Widget build(BuildContext context) {
    return CampoTexto(
      controlador: widget.controlador,
      etiqueta: widget.etiqueta,
      validador: widget.validador,
      autofillHints: widget.autofillHints,
      accionTeclado: widget.accionTeclado,
      alEnviar: widget.alEnviar,
      habilitado: widget.habilitado,
      alCambiar: widget.alCambiar,
      claveCampo: widget.claveCampo,
      esSecreto: true,
      tipoTeclado: _oculta ? TextInputType.text : TextInputType.visiblePassword,
      ocultarTexto: _oculta,
      sufijo: IconButton(
        tooltip: _oculta ? kMostrarContrasena : kOcultarContrasena,
        icon: Icon(_oculta ? Icons.visibility : Icons.visibility_off),
        onPressed: () => setState(() => _oculta = !_oculta),
      ),
    );
  }
}
