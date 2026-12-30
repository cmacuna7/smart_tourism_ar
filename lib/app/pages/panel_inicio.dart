import 'package:flutter/material.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';
import 'package:smart_tourism_ar/core/ui/atoms/boton_principal.dart';
import 'package:smart_tourism_ar/core/ui/molecules/encabezado_saludo.dart';

/// Encabezado de la pantalla de inicio (tonto: sin Riverpod): saludo ya
/// formado y acceso al reconocimiento. Debajo va el catálogo.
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EncabezadoSaludo(
          saludo: saludo,
          subtitulo: kSubtituloInicio,
          nombre: nombre,
        ),
        const SizedBox(height: Espaciado.l),
        BotonPrincipal(texto: kBotonReconocerAtractivo, onPressed: alReconocer),
      ],
    );
  }
}
