import 'package:flutter/material.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';
import 'package:smart_tourism_ar/core/ui/atoms/icono_marca.dart';

/// Molécula: cabecera de las pantallas de acceso con el icono de marca, un
/// titular serif (encabezado semántico) y un subtítulo.
class CabeceraAcceso extends StatelessWidget {
  const CabeceraAcceso({
    required this.titulo,
    required this.subtitulo,
    super.key,
  });

  final String titulo;
  final String subtitulo;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final colorTexto = tema.colorScheme.onSecondaryContainer;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const IconoMarca(),
        const SizedBox(height: Espaciado.m),
        Semantics(
          header: true,
          child: Text(
            titulo,
            style: tema.textTheme.displaySmall?.copyWith(color: colorTexto),
          ),
        ),
        const SizedBox(height: Espaciado.xs),
        Text(
          subtitulo,
          style: tema.textTheme.bodyLarge?.copyWith(color: colorTexto),
        ),
      ],
    );
  }
}
