import 'package:flutter/material.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';

/// Átomo: etiqueta en píldora (categoría, ciudad). Texto oscuro sobre menta.
class EtiquetaPildora extends StatelessWidget {
  const EtiquetaPildora({required this.texto, super.key});

  final String texto;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: tema.colorScheme.tertiaryContainer,
        shape: const StadiumBorder(),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Espaciado.m,
          vertical: Espaciado.xs,
        ),
        child: Text(
          texto,
          style: tema.textTheme.labelLarge?.copyWith(
            color: tema.colorScheme.onTertiaryContainer,
          ),
        ),
      ),
    );
  }
}
