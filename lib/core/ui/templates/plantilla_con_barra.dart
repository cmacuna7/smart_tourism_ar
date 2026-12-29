import 'package:flutter/material.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';

/// Plantilla: pantalla con contenido y barra de navegación flotante abajo.
class PlantillaConBarra extends StatelessWidget {
  const PlantillaConBarra({
    required this.contenido,
    required this.barra,
    super.key,
  });

  final Widget contenido;
  final Widget barra;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(bottom: false, child: contenido),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            Espaciado.m,
            Espaciado.s,
            Espaciado.m,
            Espaciado.s,
          ),
          child: barra,
        ),
      ),
    );
  }
}
