import 'package:flutter/material.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';

/// Plantilla: imagen a sangre arriba con botones encima y una hoja blanca de
/// esquinas superiores redondeadas que sube sobre la foto (docs/04, 3.2). La
/// [barraAccion] queda fija abajo. Tonta: todo llega por parámetros.
class PlantillaCabeceraHoja extends StatelessWidget {
  const PlantillaCabeceraHoja({
    required this.imagen,
    required this.botonesSuperiores,
    required this.contenido,
    this.barraAccion,
    super.key,
  });

  /// Imagen de fondo (ocupa [kFraccionAltoCabecera] de la altura).
  final Widget imagen;

  /// Fila de botones circulares superpuesta (atrás y favorito).
  final Widget botonesSuperiores;

  /// Contenido de la hoja.
  final Widget contenido;
  final Widget? barraAccion;

  @override
  Widget build(BuildContext context) {
    final alto = MediaQuery.sizeOf(context).height * kFraccionAltoCabecera;
    final esquema = Theme.of(context).colorScheme;
    return Scaffold(
      body: Stack(
        children: [
          SizedBox(height: alto, width: double.infinity, child: imagen),
          _Degradado(alto: alto, color: esquema.scrim),
          SingleChildScrollView(
            child: Column(
              children: [
                SizedBox(height: alto - kSolapeHoja),
                _Hoja(
                  color: esquema.surfaceContainerLowest,
                  altoMinimo: MediaQuery.sizeOf(context).height - alto,
                  hijo: contenido,
                ),
              ],
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(Espaciado.s),
              child: botonesSuperiores,
            ),
          ),
        ],
      ),
      bottomNavigationBar: barraAccion == null
          ? null
          : Material(
              color: esquema.surface,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(Espaciado.m),
                  child: barraAccion,
                ),
              ),
            ),
    );
  }
}

class _Degradado extends StatelessWidget {
  const _Degradado({required this.alto, required this.color});

  final double alto;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SizedBox(
        height: alto * kFraccionDegradadoCabecera,
        width: double.infinity,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                color.withValues(alpha: kOpacidadDegradadoImagen),
                color.withValues(alpha: 0),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Hoja extends StatelessWidget {
  const _Hoja({
    required this.color,
    required this.altoMinimo,
    required this.hijo,
  });

  final Color color;
  final double altoMinimo;
  final Widget hijo;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(Radios.hoja),
        ),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: double.infinity,
          minHeight: altoMinimo,
        ),
        child: Padding(padding: const EdgeInsets.all(Espaciado.l), child: hijo),
      ),
    );
  }
}
