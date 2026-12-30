import 'package:flutter/material.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';
import 'package:smart_tourism_ar/core/ui/atoms/etiqueta_pildora.dart';
import 'package:smart_tourism_ar/core/ui/atoms/imagen_con_marcador.dart';

/// Organismo: tarjeta de un atractivo del catálogo con imagen, categoría,
/// nombre y resumen. Tonta: todo llega por parámetros. Toda la tarjeta es un
/// único control táctil con una etiqueta accesible.
class TarjetaAtractivo extends StatelessWidget {
  const TarjetaAtractivo({
    required this.nombre,
    required this.categoria,
    required this.resumen,
    required this.alPulsar,
    this.rutaAsset,
    this.url,
    super.key,
  });

  final String nombre;
  final String categoria;
  final String resumen;
  final String? rutaAsset;
  final String? url;
  final VoidCallback alPulsar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Semantics(
      button: true,
      label: '$nombre. $categoria. $resumen',
      hint: kHintAbrirFicha,
      excludeSemantics: true,
      onTap: alPulsar,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: alPulsar,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ImagenConMarcador(
                descripcion: descripcionFotoAtractivo(nombre),
                rutaAsset: rutaAsset,
                url: url,
                alto: kAltoImagenTarjeta,
                anchoDecodificacion: kAnchoDecodificacionTarjeta,
              ),
              Padding(
                padding: const EdgeInsets.all(Espaciado.m),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    EtiquetaPildora(texto: categoria),
                    const SizedBox(height: Espaciado.s),
                    Text(nombre, style: tema.textTheme.headlineSmall),
                    const SizedBox(height: Espaciado.xs),
                    Text(
                      resumen,
                      style: tema.textTheme.bodyMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
