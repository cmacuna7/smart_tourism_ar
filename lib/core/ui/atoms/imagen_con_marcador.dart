import 'package:flutter/material.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';

/// Átomo: imagen de un atractivo desde un asset empaquetado o una URL https.
///
/// Prioriza [rutaAsset] (funciona sin conexión) y cae a [url] si el asset
/// falta. Si ninguna fuente carga, muestra un marcador con icono, sin fallo
/// visible. [descripcion] es la descripción accesible en ambos casos.
/// [anchoDecodificacion] (dp) acota el tamaño decodificado en memoria.
class ImagenConMarcador extends StatelessWidget {
  const ImagenConMarcador({
    required this.descripcion,
    required this.anchoDecodificacion,
    this.rutaAsset,
    this.url,
    this.alto,
    super.key,
  });

  final String descripcion;
  final String? rutaAsset;
  final String? url;
  final double anchoDecodificacion;
  final double? alto;

  @override
  Widget build(BuildContext context) {
    final ancho = (anchoDecodificacion * MediaQuery.devicePixelRatioOf(context))
        .round();
    return Semantics(
      image: true,
      label: descripcion,
      excludeSemantics: true,
      child: SizedBox(
        height: alto,
        width: double.infinity,
        child: _imagen(ancho),
      ),
    );
  }

  Widget _imagen(int cacheWidth) {
    final asset = rutaAsset;
    if (asset != null) {
      return Image.asset(
        asset,
        fit: BoxFit.cover,
        cacheWidth: cacheWidth,
        gaplessPlayback: true,
        errorBuilder: (context, error, pila) => _desdeUrl(context, cacheWidth),
      );
    }
    return Builder(builder: (context) => _desdeUrl(context, cacheWidth));
  }

  Widget _desdeUrl(BuildContext context, int cacheWidth) {
    final direccion = url;
    if (direccion == null) return const _MarcadorImagen();
    return Image.network(
      direccion,
      fit: BoxFit.cover,
      cacheWidth: cacheWidth,
      gaplessPlayback: true,
      errorBuilder: (context, error, pila) => const _MarcadorImagen(),
    );
  }
}

class _MarcadorImagen extends StatelessWidget {
  const _MarcadorImagen();

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return ColoredBox(
      color: esquema.secondaryContainer,
      child: Center(
        child: Icon(
          Icons.landscape,
          size: kTamanoIconoMarcador,
          color: esquema.onSecondaryContainer,
        ),
      ),
    );
  }
}
