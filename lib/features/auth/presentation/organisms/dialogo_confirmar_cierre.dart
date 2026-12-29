import 'package:flutter/material.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';

/// Organismo: diálogo para confirmar el cierre de sesión cuando se podrían
/// perder operaciones sin sincronizar (hay pendientes o no se pudo
/// comprobarlo). Devuelve `true` si el usuario confirma; cancelar, tocar fuera
/// o el botón atrás devuelven `false` o `null`, que equivalen a cancelar.
class DialogoConfirmarCierre extends StatelessWidget {
  const DialogoConfirmarCierre({
    required this.titulo,
    required this.mensaje,
    required this.textoConfirmar,
    super.key,
  });

  final String titulo;
  final String mensaje;
  final String textoConfirmar;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(titulo),
      content: Text(mensaje),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text(kBotonCancelar),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(textoConfirmar),
        ),
      ],
    );
  }
}
