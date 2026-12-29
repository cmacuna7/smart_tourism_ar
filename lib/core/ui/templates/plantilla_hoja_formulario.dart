import 'package:flutter/material.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';

/// Plantilla: cabecera sobre fondo lavanda y hoja blanca de esquinas
/// superiores redondeadas con el formulario (docs/04, sección 3.3). Todo se
/// desplaza junto, también con el teclado abierto o fuentes grandes.
class PlantillaHojaFormulario extends StatelessWidget {
  const PlantillaHojaFormulario({
    required this.cabecera,
    required this.hoja,
    super.key,
  });

  final Widget cabecera;
  final Widget hoja;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: esquema.secondaryContainer,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(Espaciado.l),
                child: cabecera,
              ),
            ),
            SliverFillRemaining(
              hasScrollBody: false,
              child: _HojaBlanca(color: esquema.surfaceContainerLowest, hoja),
            ),
          ],
        ),
      ),
    );
  }
}

class _HojaBlanca extends StatelessWidget {
  const _HojaBlanca(this.contenido, {required this.color});

  final Widget contenido;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(Radios.hoja),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: kAnchoMaximoFormulario),
            child: Padding(
              padding: const EdgeInsets.all(Espaciado.l),
              child: contenido,
            ),
          ),
        ),
      ),
    );
  }
}
