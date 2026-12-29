import 'package:flutter/material.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';
import 'package:smart_tourism_ar/core/ui/atoms/boton_principal.dart';
import 'package:smart_tourism_ar/core/ui/molecules/aviso_error.dart';
import 'package:smart_tourism_ar/core/ui/molecules/campo_contrasena.dart';
import 'package:smart_tourism_ar/core/ui/molecules/campo_texto.dart';
import 'package:smart_tourism_ar/core/utils/validadores.dart';

/// Organismo: formulario de inicio de sesión. Valida en el cliente con los
/// validadores del dominio antes de llamar a [alEnviar] (RF-01-E03).
class FormularioInicioSesion extends StatefulWidget {
  const FormularioInicioSesion({
    required this.enviando,
    required this.alEnviar,
    required this.alIrARegistro,
    this.mensajeError,
    super.key,
  });

  final bool enviando;
  final String? mensajeError;
  final void Function(String correo, String contrasena) alEnviar;
  final VoidCallback alIrARegistro;

  @override
  State<FormularioInicioSesion> createState() => _FormularioInicioSesionState();
}

class _FormularioInicioSesionState extends State<FormularioInicioSesion> {
  final _clave = GlobalKey<FormState>();
  final _correo = TextEditingController();
  final _contrasena = TextEditingController();

  @override
  void dispose() {
    _correo.dispose();
    _contrasena.dispose();
    super.dispose();
  }

  void _enviar() {
    if (widget.enviando) return;
    if (!(_clave.currentState?.validate() ?? false)) return;
    widget.alEnviar(_correo.text, _contrasena.text);
  }

  @override
  Widget build(BuildContext context) {
    return AutofillGroup(
      onDisposeAction: AutofillContextAction.cancel,
      child: Form(
        key: _clave,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AvisoError(mensaje: widget.mensajeError),
            CampoTexto(
              controlador: _correo,
              etiqueta: kEtiquetaCorreo,
              tipoTeclado: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.username],
              accionTeclado: TextInputAction.next,
              habilitado: !widget.enviando,
              validador: (v) => validarCorreo(v ?? ''),
            ),
            const SizedBox(height: Espaciado.m),
            CampoContrasena(
              controlador: _contrasena,
              etiqueta: kEtiquetaContrasena,
              autofillHints: const [AutofillHints.password],
              accionTeclado: TextInputAction.done,
              alEnviar: _enviar,
              habilitado: !widget.enviando,
              validador: (v) => validarContrasenaPresente(v ?? ''),
            ),
            const SizedBox(height: Espaciado.l),
            BotonPrincipal(
              texto: kBotonIniciarSesion,
              cargando: widget.enviando,
              onPressed: _enviar,
            ),
            const SizedBox(height: Espaciado.s),
            TextButton(
              onPressed: widget.enviando ? null : widget.alIrARegistro,
              child: const Text(kEnlaceIrARegistro),
            ),
          ],
        ),
      ),
    );
  }
}
