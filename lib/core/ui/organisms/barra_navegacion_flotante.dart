import 'package:flutter/material.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';
import 'package:smart_tourism_ar/core/ui/molecules/item_barra.dart';

/// Datos de un ítem de [BarraNavegacionFlotante].
class DatosItemBarra {
  const DatosItemBarra({
    required this.icono,
    required this.etiqueta,
    this.destacado = false,
  });

  final IconData icono;
  final String etiqueta;
  final bool destacado;
}

/// Organismo: barra inferior en píldora flotante. Tonta: recibe los ítems, el
/// índice seleccionado (`-1` si ninguno) y un callback con el índice pulsado.
class BarraNavegacionFlotante extends StatelessWidget {
  const BarraNavegacionFlotante({
    required this.items,
    required this.indiceSeleccionado,
    required this.alSeleccionar,
    super.key,
  });

  final List<DatosItemBarra> items;
  final int indiceSeleccionado;
  final ValueChanged<int> alSeleccionar;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return Semantics(
      container: true,
      label: kEtiquetaBarraNavegacion,
      child: Material(
        color: esquema.surfaceContainerLowest,
        elevation: Espaciado.s,
        shadowColor: esquema.shadow,
        shape: const StadiumBorder(),
        child: SizedBox(
          height: kAltoBarraFlotante,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (final (indice, item) in items.indexed)
                ItemBarra(
                  icono: item.icono,
                  etiqueta: item.etiqueta,
                  destacado: item.destacado,
                  seleccionado: indice == indiceSeleccionado,
                  alPulsar: () => alSeleccionar(indice),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
