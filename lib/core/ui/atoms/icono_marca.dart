import 'package:flutter/material.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';

/// Átomo: icono decorativo de la marca (excluido de la accesibilidad).
class IconoMarca extends StatelessWidget {
  const IconoMarca({super.key});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Icon(
        Icons.travel_explore,
        size: kTamanoIconoMarca,
        color: Theme.of(context).colorScheme.primary,
      ),
    );
  }
}
