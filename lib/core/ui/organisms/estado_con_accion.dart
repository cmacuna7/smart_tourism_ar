import 'package:flutter/material.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';
import 'package:smart_tourism_ar/core/ui/atoms/boton_principal.dart';
import 'package:smart_tourism_ar/core/ui/molecules/estado_vacio.dart';

/// Organismo: estado vacío o de error con una acción (reintentar, volver).
/// Con [textoAccion] o [alAccionar] nulos no muestra el botón.
class EstadoConAccion extends StatelessWidget {
  const EstadoConAccion({
    required this.icono,
    required this.titulo,
    required this.mensaje,
    this.textoAccion,
    this.alAccionar,
    super.key,
  });

  final IconData icono;
  final String titulo;
  final String mensaje;
  final String? textoAccion;
  final VoidCallback? alAccionar;

  @override
  Widget build(BuildContext context) {
    final texto = textoAccion;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        EstadoVacio(icono: icono, titulo: titulo, mensaje: mensaje),
        if (texto != null && alAccionar != null) ...[
          const SizedBox(height: Espaciado.l),
          BotonPrincipal(texto: texto, onPressed: alAccionar),
        ],
      ],
    );
  }
}
