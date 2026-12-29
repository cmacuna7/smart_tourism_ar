import 'package:flutter/material.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';

/// Molécula: estado vacío o "próximamente" con icono, titular y mensaje.
class EstadoVacio extends StatelessWidget {
  const EstadoVacio({
    required this.icono,
    required this.titulo,
    required this.mensaje,
    super.key,
  });

  final IconData icono;
  final String titulo;
  final String mensaje;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: Icon(
            icono,
            size: kTamanoIconoEstado,
            color: tema.colorScheme.primary,
          ),
        ),
        const SizedBox(height: Espaciado.m),
        Semantics(
          header: true,
          child: Text(
            titulo,
            style: tema.textTheme.headlineMedium,
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: Espaciado.s),
        Text(
          mensaje,
          style: tema.textTheme.bodyLarge,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
