import 'package:flutter/material.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';

/// Átomo: círculo con la inicial del nombre (sin foto de perfil). Decorativo:
/// el nombre completo se anuncia en el texto contiguo.
class AvatarInicial extends StatelessWidget {
  const AvatarInicial({required this.nombre, super.key});

  final String nombre;

  /// Primera letra en mayúscula, o `?` si el nombre está vacío.
  static String inicialDe(String nombre) {
    final limpio = nombre.trim();
    return limpio.isEmpty ? '?' : limpio.characters.first.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return ExcludeSemantics(
      child: Container(
        width: kTamanoAvatar,
        height: kTamanoAvatar,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: tema.colorScheme.secondaryContainer,
          shape: BoxShape.circle,
        ),
        child: Text(
          inicialDe(nombre),
          style: tema.textTheme.titleLarge?.copyWith(
            color: tema.colorScheme.onSecondaryContainer,
          ),
        ),
      ),
    );
  }
}
