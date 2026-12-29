import 'package:flutter/material.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';
import 'package:smart_tourism_ar/core/ui/atoms/boton_principal.dart';
import 'package:smart_tourism_ar/core/ui/molecules/encabezado_saludo.dart';

/// Contenido de la pantalla de inicio (tonto: sin Riverpod): saludo ya
/// formado, una tarjeta de "próximamente" donde irá el catálogo y el acceso
/// al reconocimiento.
class PanelInicio extends StatelessWidget {
  const PanelInicio({
    required this.saludo,
    required this.nombre,
    required this.alReconocer,
    super.key,
  });

  /// Saludo ya formado, p. ej. "Hola, Ana".
  final String saludo;

  /// Nombre del que se toma la inicial del avatar.
  final String nombre;
  final VoidCallback alReconocer;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(Espaciado.l),
      children: [
        EncabezadoSaludo(
          saludo: saludo,
          subtitulo: kSubtituloInicio,
          nombre: nombre,
        ),
        const SizedBox(height: Espaciado.xl),
        Card(
          color: tema.colorScheme.secondaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(Espaciado.l),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    kTituloExplorarPronto,
                    style: tema.textTheme.headlineSmall?.copyWith(
                      color: tema.colorScheme.onSecondaryContainer,
                    ),
                  ),
                ),
                const SizedBox(height: Espaciado.s),
                Text(
                  kMensajeExplorarPronto,
                  style: tema.textTheme.bodyMedium?.copyWith(
                    color: tema.colorScheme.onSecondaryContainer,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: Espaciado.l),
        BotonPrincipal(texto: kBotonReconocerAtractivo, onPressed: alReconocer),
      ],
    );
  }
}
