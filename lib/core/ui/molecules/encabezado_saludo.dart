import 'package:flutter/material.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';
import 'package:smart_tourism_ar/core/ui/atoms/avatar_inicial.dart';

/// Molécula: avatar con inicial, saludo (encabezado semántico) y subtítulo.
class EncabezadoSaludo extends StatelessWidget {
  const EncabezadoSaludo({
    required this.saludo,
    required this.subtitulo,
    required this.nombre,
    super.key,
  });

  /// Texto completo del saludo, p. ej. "Hola, Ana".
  final String saludo;
  final String subtitulo;

  /// Nombre del que se toma la inicial del avatar.
  final String nombre;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Row(
      children: [
        AvatarInicial(nombre: nombre),
        const SizedBox(width: Espaciado.m),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  saludo,
                  style: textos.headlineSmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(subtitulo, style: textos.bodyMedium),
            ],
          ),
        ),
      ],
    );
  }
}
