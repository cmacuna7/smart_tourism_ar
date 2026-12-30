import 'package:flutter/material.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';

/// Organismo: acciones de la ficha que llegan en fases posteriores (cómo
/// llegar, marcar como visitado). Se muestran deshabilitadas con una
/// explicación visible y accesible; no hacen nada todavía.
class AccionesProximas extends StatelessWidget {
  const AccionesProximas({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Wrap(
          spacing: Espaciado.s,
          runSpacing: Espaciado.s,
          children: [
            _AccionDeshabilitada(Icons.directions, kBotonComoLlegar),
            _AccionDeshabilitada(Icons.check_circle, kBotonMarcarVisitado),
          ],
        ),
        const SizedBox(height: Espaciado.s),
        Text(
          kAvisoAccionesProximas,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _AccionDeshabilitada extends StatelessWidget {
  const _AccionDeshabilitada(this.icono, this.texto);

  final IconData icono;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      hint: kHintDisponibleProximamente,
      child: OutlinedButton.icon(
        onPressed: null,
        icon: Icon(icono),
        label: Text(texto),
      ),
    );
  }
}
