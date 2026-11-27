import 'package:flutter/material.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';

/// Plantilla: pantalla con el contenido centrado, con desplazamiento para
/// tamaños de fuente grandes y respetando las áreas seguras.
class PlantillaCentrada extends StatelessWidget {
  const PlantillaCentrada({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Espaciado.l),
            child: child,
          ),
        ),
      ),
    );
  }
}
