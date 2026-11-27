import 'package:flutter/material.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';
import 'package:smart_tourism_ar/core/ui/atoms/icono_marca.dart';

/// Molécula: icono de marca, título (encabezado semántico) y lema.
class EncabezadoMarca extends StatelessWidget {
  const EncabezadoMarca({required this.titulo, required this.lema, super.key});

  final String titulo;
  final String lema;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const IconoMarca(),
        const SizedBox(height: Espaciado.l),
        Semantics(
          header: true,
          child: Text(
            titulo,
            style: textos.headlineMedium,
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: Espaciado.s),
        Text(lema, style: textos.bodyLarge, textAlign: TextAlign.center),
      ],
    );
  }
}
