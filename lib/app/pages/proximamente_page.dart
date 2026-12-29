import 'package:flutter/material.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';
import 'package:smart_tourism_ar/core/ui/molecules/estado_vacio.dart';

/// Marcador de una sección aún no implementada. Con [tituloAppBar] se muestra
/// como pantalla propia con barra superior y botón atrás; sin él, dentro de la
/// barra de navegación.
class ProximamentePage extends StatelessWidget {
  const ProximamentePage({required this.icono, this.tituloAppBar, super.key});

  final IconData icono;
  final String? tituloAppBar;

  @override
  Widget build(BuildContext context) {
    final contenido = Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(Espaciado.l),
        child: EstadoVacio(
          icono: icono,
          titulo: kTituloProximamente,
          mensaje: kMensajeProximamente,
        ),
      ),
    );
    final titulo = tituloAppBar;
    if (titulo == null) return contenido;
    return Scaffold(
      appBar: AppBar(title: Text(titulo)),
      body: SafeArea(child: contenido),
    );
  }
}
