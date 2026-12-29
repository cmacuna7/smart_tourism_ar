import 'package:flutter/material.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';

/// Molécula: mensaje de error de un formulario. Es una región viva: los
/// lectores de pantalla lo anuncian al aparecer. Con [mensaje] nulo no ocupa
/// espacio; con mensaje deja un margen inferior para el contenido siguiente.
class AvisoError extends StatelessWidget {
  const AvisoError({required this.mensaje, super.key});

  final String? mensaje;

  @override
  Widget build(BuildContext context) {
    final texto = mensaje;
    if (texto == null) return const SizedBox.shrink();
    final esquema = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: Espaciado.m),
      child: Semantics(
        liveRegion: true,
        container: true,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: esquema.errorContainer,
            borderRadius: BorderRadius.circular(Radios.campo),
          ),
          child: Padding(
            padding: const EdgeInsets.all(Espaciado.m),
            child: Row(
              children: [
                ExcludeSemantics(
                  child: Icon(Icons.error_outline, color: esquema.error),
                ),
                const SizedBox(width: Espaciado.s),
                Expanded(
                  child: Text(
                    texto,
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: esquema.onErrorContainer),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
