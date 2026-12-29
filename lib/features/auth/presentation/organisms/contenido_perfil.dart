import 'package:flutter/material.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';
import 'package:smart_tourism_ar/core/ui/atoms/avatar_inicial.dart';
import 'package:smart_tourism_ar/core/ui/molecules/aviso_error.dart';

/// Organismo: datos del perfil (inicial, nombre y correo) y botón para cerrar
/// sesión. Con [cerrando] el botón se deshabilita y muestra progreso.
class ContenidoPerfil extends StatelessWidget {
  const ContenidoPerfil({
    required this.nombre,
    required this.correo,
    required this.cerrando,
    required this.alCerrarSesion,
    this.mensajeError,
    super.key,
  });

  final String nombre;
  final String correo;
  final bool cerrando;
  final String? mensajeError;
  final VoidCallback alCerrarSesion;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(Espaciado.l),
      children: [
        Row(
          children: [
            AvatarInicial(nombre: nombre),
            const SizedBox(width: Espaciado.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(nombre, style: textos.headlineSmall),
                  ),
                  Text(correo, style: textos.bodyMedium),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: Espaciado.xl),
        AvisoError(mensaje: mensajeError),
        OutlinedButton.icon(
          onPressed: cerrando ? null : alCerrarSesion,
          icon: cerrando
              ? const SizedBox.square(
                  dimension: kTamanoIndicadorBoton,
                  child: CircularProgressIndicator(
                    strokeWidth: kGrosorProgresoBoton,
                    semanticsLabel: kCerrandoSesion,
                  ),
                )
              : const Icon(Icons.logout),
          label: const Text(kBotonCerrarSesion),
        ),
      ],
    );
  }
}
