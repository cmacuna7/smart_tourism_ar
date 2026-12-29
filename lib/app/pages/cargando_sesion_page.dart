import 'package:flutter/material.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';
import 'package:smart_tourism_ar/core/ui/molecules/encabezado_marca.dart';
import 'package:smart_tourism_ar/core/ui/templates/plantilla_centrada.dart';

/// Pantalla de espera mientras se resuelve la sesión al arrancar: evita el
/// parpadeo de la pantalla de acceso (RF-01-E08). Sin ViewModel.
class CargandoSesionPage extends StatelessWidget {
  const CargandoSesionPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlantillaCentrada(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          EncabezadoMarca(titulo: kNombreApp, lema: kLemaApp),
          SizedBox(height: Espaciado.xl),
          CircularProgressIndicator(semanticsLabel: kCargandoSesion),
        ],
      ),
    );
  }
}
