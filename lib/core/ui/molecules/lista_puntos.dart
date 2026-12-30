import 'package:flutter/material.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';

/// Molécula: lista de textos cortos con un punto delante (datos clave).
class ListaPuntos extends StatelessWidget {
  const ListaPuntos({required this.elementos, super.key});

  final List<String> elementos;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final elemento in elementos)
          Padding(
            padding: const EdgeInsets.only(bottom: Espaciado.xs),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExcludeSemantics(
                  child: Icon(
                    Icons.circle,
                    size: Espaciado.s,
                    color: tema.colorScheme.primary,
                  ),
                ),
                const SizedBox(width: Espaciado.s),
                Expanded(
                  child: Text(elemento, style: tema.textTheme.bodyLarge),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
