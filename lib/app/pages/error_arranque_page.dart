import 'package:flutter/material.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/theme/tema_app.dart';
import 'package:smart_tourism_ar/core/ui/molecules/encabezado_marca.dart';
import 'package:smart_tourism_ar/core/ui/templates/plantilla_centrada.dart';

/// Pantalla mínima de fallo seguro cuando el arranque no se completa: sin
/// trazas ni detalles internos.
class ErrorArranqueApp extends StatelessWidget {
  const ErrorArranqueApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: kNombreApp,
      theme: TemaApp.claro,
      darkTheme: TemaApp.oscuro,
      home: const PlantillaCentrada(
        child: EncabezadoMarca(titulo: kNombreApp, lema: kMensajeErrorArranque),
      ),
    );
  }
}
