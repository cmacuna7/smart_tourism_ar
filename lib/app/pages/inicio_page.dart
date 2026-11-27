import 'package:flutter/material.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/ui/molecules/encabezado_marca.dart';
import 'package:smart_tourism_ar/core/ui/templates/plantilla_centrada.dart';

/// Página de arranque provisional de la Fase 0. Sin ViewModel todavía.
class InicioPage extends StatelessWidget {
  const InicioPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlantillaCentrada(
      child: EncabezadoMarca(titulo: kNombreApp, lema: kLemaApp),
    );
  }
}
