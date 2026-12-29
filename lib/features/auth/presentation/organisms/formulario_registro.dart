import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';
import 'package:smart_tourism_ar/core/ui/atoms/boton_principal.dart';
import 'package:smart_tourism_ar/core/ui/molecules/aviso_error.dart';
import 'package:smart_tourism_ar/core/ui/molecules/campo_contrasena.dart';
import 'package:smart_tourism_ar/core/ui/molecules/campo_texto.dart';
import 'package:smart_tourism_ar/core/utils/validadores.dart';

/// Organismo: formulario de registro (nombre, correo, contraseña y
/// confirmación). Valida en el cliente antes de llamar a [alEnviar]
/// (RF-01-E03); la confirmación solo existe en la UI.
class FormularioRegistro extends StatefulWidget {
  const FormularioRegistro({
    required this.enviando,
    required this.alEnviar,
    required this.alIrAIniciarSesion,
    this.mensajeError,
    super.key,
  });

  final bool enviando;
  final String? mensajeError;
  final void Function(String nombre, String correo, String contrasena) alEnviar;
  final VoidCallback alIrAIniciarSesion;

  @override
  State<FormularioRegistro> createState() => _FormularioRegistroState();
}

class _FormularioRegistroState extends State<FormularioRegistro> {
  final _clave = GlobalKey<FormState>();
  final _nombre = TextEditingController();
  final _correo = TextEditingController();
  final _contrasena = TextEditingController();
  final _confirmacion = TextEditingController();
  final _claveConfirmacion = GlobalKey<FormFieldState<String>>();

  @override
  void dispose() {
    _nombre.dispose();
    _correo.dispose();
    _contrasena.dispose();
    _confirmacion.dispose();
    super.dispose();
  }

  void _enviar() {
    if (widget.enviando) return;
    if (!(_clave.currentState?.validate() ?? false)) return;
    widget.alEnviar(_nombre.text, _correo.text, _contrasena.text);
  }

  /// Al editar la contraseña se revalida la confirmación (si ya se escribió),
  /// para que el error de "no coinciden" no quede obsoleto.
  void _revalidarConfirmacion(String _) {
    if (_confirmacion.text.isNotEmpty) {
      _claveConfirmacion.currentState?.validate();
    }
  }

  String? _validarConfirmacion(String? valor) {
    if (valor == null || valor.isEmpty) return kErrorConfirmacionVacia;
    return valor == _contrasena.text ? null : kErrorContrasenasDistintas;
  }

  @override
  Widget build(BuildContext context) {
    final habilitado = !widget.enviando;
    return AutofillGroup(
      onDisposeAction: AutofillContextAction.cancel,
      child: Form(
        key: _clave,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AvisoError(mensaje: widget.mensajeError),
            CampoTexto(
              controlador: _nombre,
              etiqueta: kEtiquetaNombre,
              tipoTeclado: TextInputType.name,
              autofillHints: const [AutofillHints.name],
              accionTeclado: TextInputAction.next,
              capitalizacion: TextCapitalization.words,
              formateadores: [
                LengthLimitingTextInputFormatter(kLongitudMaximaNombre),
              ],
              habilitado: habilitado,
              validador: (v) => validarNombreUsuario(v ?? ''),
            ),
            const SizedBox(height: Espaciado.m),
            CampoTexto(
              controlador: _correo,
              etiqueta: kEtiquetaCorreo,
              tipoTeclado: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              accionTeclado: TextInputAction.next,
              habilitado: habilitado,
              validador: (v) => validarCorreo(v ?? ''),
            ),
            const SizedBox(height: Espaciado.m),
            CampoContrasena(
              controlador: _contrasena,
              etiqueta: kEtiquetaContrasena,
              autofillHints: const [AutofillHints.newPassword],
              accionTeclado: TextInputAction.next,
              alCambiar: _revalidarConfirmacion,
              habilitado: habilitado,
              validador: (v) => validarContrasenaNueva(v ?? ''),
            ),
            const SizedBox(height: Espaciado.m),
            CampoContrasena(
              controlador: _confirmacion,
              etiqueta: kEtiquetaConfirmarContrasena,
              claveCampo: _claveConfirmacion,
              autofillHints: const [AutofillHints.newPassword],
              accionTeclado: TextInputAction.done,
              alEnviar: _enviar,
              habilitado: habilitado,
              validador: _validarConfirmacion,
            ),
            const SizedBox(height: Espaciado.l),
            BotonPrincipal(
              texto: kBotonRegistrarse,
              cargando: widget.enviando,
              onPressed: _enviar,
            ),
            const SizedBox(height: Espaciado.s),
            TextButton(
              onPressed: habilitado ? widget.alIrAIniciarSesion : null,
              child: const Text(kEnlaceIrAIniciarSesion),
            ),
          ],
        ),
      ),
    );
  }
}
