import 'package:flutter/material.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';

/// Molécula: icono decorativo con un texto (ubicación, coordenadas).
class FilaIconoTexto extends StatelessWidget {
  const FilaIconoTexto({required this.icono, required this.texto, super.key});

  final IconData icono;
  final String texto;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(child: Icon(icono, color: tema.colorScheme.primary)),
        const SizedBox(width: Espaciado.s),
        Expanded(child: Text(texto, style: tema.textTheme.bodyMedium)),
      ],
    );
  }
}
