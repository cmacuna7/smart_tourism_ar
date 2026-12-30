import 'package:flutter/material.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';

/// Átomo: botón circular blanco con un icono, pensado para ir sobre una
/// imagen (atrás, favorito). Área táctil de 48 dp y etiqueta accesible
/// obligatoria. Con [alPulsar] nulo queda deshabilitado; [pista] explica por
/// qué (se anuncia como sugerencia).
class BotonCircular extends StatelessWidget {
  const BotonCircular({
    required this.icono,
    required this.etiqueta,
    required this.alPulsar,
    this.pista,
    super.key,
  });

  final IconData icono;
  final String etiqueta;
  final VoidCallback? alPulsar;
  final String? pista;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return Semantics(
      container: true,
      button: true,
      enabled: alPulsar != null,
      label: etiqueta,
      hint: pista,
      excludeSemantics: true,
      onTap: alPulsar,
      child: SizedBox.square(
        dimension: kAreaTactilMinima,
        child: Material(
          color: esquema.surfaceContainerLowest.withValues(
            alpha: kOpacidadBotonCircular,
          ),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: alPulsar,
            child: Icon(
              icono,
              color: alPulsar == null
                  ? esquema.onSurfaceVariant
                  : esquema.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}
