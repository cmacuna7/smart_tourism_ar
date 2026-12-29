import 'package:flutter/material.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';

/// Molécula: ítem de la barra inferior. El seleccionado va en círculo coral;
/// el destacado (acción central) siempre lo lleva y es más grande. La etiqueta
/// es solo semántica: visualmente son iconos, como en la referencia.
class ItemBarra extends StatelessWidget {
  const ItemBarra({
    required this.icono,
    required this.etiqueta,
    required this.seleccionado,
    required this.alPulsar,
    this.destacado = false,
    super.key,
  });

  final IconData icono;
  final String etiqueta;
  final bool seleccionado;
  final bool destacado;
  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final conFondo = seleccionado || destacado;
    final diametro = destacado ? kTamanoBotonCentral : kAreaTactilMinima;
    return Semantics(
      button: true,
      selected: seleccionado,
      enabled: true,
      label: etiqueta,
      child: Material(
        color: conFondo ? esquema.primary : Colors.transparent,
        shape: const CircleBorder(),
        child: InkResponse(
          onTap: alPulsar,
          radius: diametro / 2 + Espaciado.xs,
          child: SizedBox.square(
            dimension: diametro,
            child: Icon(
              icono,
              color: conFondo ? esquema.onPrimary : esquema.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}
