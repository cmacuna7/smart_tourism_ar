import 'package:flutter/material.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';

/// Molécula: aviso informativo no bloqueante (p. ej. "mostrando datos
/// guardados"). Región viva: los lectores de pantalla lo anuncian al aparecer.
class AvisoInformativo extends StatelessWidget {
  const AvisoInformativo({
    required this.mensaje,
    this.icono = Icons.info_outline,
    super.key,
  });

  final String mensaje;
  final IconData icono;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final esquema = tema.colorScheme;
    return Semantics(
      liveRegion: true,
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: esquema.secondaryContainer,
          borderRadius: BorderRadius.circular(Radios.campo),
        ),
        child: Padding(
          padding: const EdgeInsets.all(Espaciado.m),
          child: Row(
            children: [
              ExcludeSemantics(
                child: Icon(icono, color: esquema.onSecondaryContainer),
              ),
              const SizedBox(width: Espaciado.s),
              Expanded(
                child: Text(
                  mensaje,
                  style: tema.textTheme.bodyMedium?.copyWith(
                    color: esquema.onSecondaryContainer,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
