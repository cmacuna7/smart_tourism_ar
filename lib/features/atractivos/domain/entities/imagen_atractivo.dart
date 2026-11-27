/// Imagen de un atractivo: asset empaquetado y/o URL https (ADR 0005).
/// No es `const` porque valida el esquema de la URL.
final class ImagenAtractivo {
  ImagenAtractivo({required this.orden, this.rutaAsset, this.url})
    : assert(orden >= 0, 'El orden no puede ser negativo'),
      assert(rutaAsset != null || url != null, 'Se requiere rutaAsset o url'),
      assert(
        url == null || url.startsWith('https://'),
        'La URL debe usar https',
      );

  /// 0 = imagen principal.
  final int orden;

  /// Asset empaquetado en la app (funciona sin conexión).
  final String? rutaAsset;

  /// URL https pública (alternativa; sin Firebase Storage).
  final String? url;
}
