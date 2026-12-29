import 'package:flutter/material.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';

/// Átomo: botón principal en píldora. Con [cargando] se deshabilita (evita el
/// doble envío) y muestra un indicador de progreso anunciado a lectores de
/// pantalla.
class BotonPrincipal extends StatelessWidget {
  const BotonPrincipal({
    required this.texto,
    required this.onPressed,
    this.cargando = false,
    super.key,
  });

  final String texto;
  final VoidCallback? onPressed;
  final bool cargando;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: cargando ? null : onPressed,
      child: cargando ? _contenidoCargando(context) : Text(texto),
    );
  }

  Widget _contenidoCargando(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(
          dimension: kTamanoIndicadorBoton,
          child: CircularProgressIndicator(
            strokeWidth: kGrosorProgresoBoton,
            color: color,
            semanticsLabel: kEnviandoDatos,
          ),
        ),
        const SizedBox(width: Espaciado.s),
        Flexible(child: Text(texto)),
      ],
    );
  }
}
