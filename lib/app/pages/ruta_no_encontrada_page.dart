import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:smart_tourism_ar/app/router/rutas.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';
import 'package:smart_tourism_ar/core/ui/molecules/estado_vacio.dart';
import 'package:smart_tourism_ar/core/ui/templates/plantilla_centrada.dart';

/// Pantalla para rutas desconocidas o fallos de navegación. No muestra la URI
/// ni la excepción (B-6); solo ofrece volver al inicio, y el `redirect` decide
/// si eso lleva al inicio o al login.
class RutaNoEncontradaPage extends StatelessWidget {
  const RutaNoEncontradaPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PlantillaCentrada(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const EstadoVacio(
            icono: Icons.explore_off,
            titulo: kTituloRutaNoEncontrada,
            mensaje: kMensajeRutaNoEncontrada,
          ),
          const SizedBox(height: Espaciado.l),
          FilledButton(
            onPressed: () => context.go(Rutas.inicioPath),
            child: const Text(kBotonIrAlInicio),
          ),
        ],
      ),
    );
  }
}
