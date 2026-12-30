import 'package:flutter/material.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';

/// Molécula: campo de búsqueda con icono y botón para borrar. Tonta: el
/// [controlador] y los callbacks llegan por parámetros.
class CampoBusqueda extends StatelessWidget {
  const CampoBusqueda({
    required this.controlador,
    required this.etiqueta,
    required this.alCambiar,
    required this.alLimpiar,
    super.key,
  });

  final TextEditingController controlador;
  final String etiqueta;
  final ValueChanged<String> alCambiar;
  final VoidCallback alLimpiar;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controlador,
      builder: (context, valor, _) => TextField(
        controller: controlador,
        onChanged: alCambiar,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          labelText: etiqueta,
          prefixIcon: const ExcludeSemantics(child: Icon(Icons.search)),
          suffixIcon: valor.text.isEmpty
              ? null
              : IconButton(
                  tooltip: kLimpiarBusqueda,
                  icon: const Icon(Icons.close),
                  onPressed: alLimpiar,
                ),
        ),
      ),
    );
  }
}
