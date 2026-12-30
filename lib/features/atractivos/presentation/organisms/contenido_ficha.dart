import 'package:flutter/material.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';
import 'package:smart_tourism_ar/core/ui/atoms/etiqueta_pildora.dart';
import 'package:smart_tourism_ar/core/ui/molecules/fila_icono_texto.dart';
import 'package:smart_tourism_ar/core/ui/molecules/lista_puntos.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/etiquetas_atractivo.dart';

/// Organismo: contenido de la hoja de la ficha (nombre, ubicación, historia,
/// cultura, datos clave y texto de la narración). Tonto: los controles de
/// narración y las acciones llegan ya construidos.
class ContenidoFicha extends StatelessWidget {
  const ContenidoFicha({
    required this.atractivo,
    required this.controlesNarracion,
    required this.acciones,
    super.key,
  });

  final AtractivoTuristico atractivo;
  final Widget controlesNarracion;
  final Widget acciones;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final datosClave = atractivo.contenidoAr?.datosClave ?? const <String>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(atractivo.nombre, style: tema.textTheme.headlineLarge),
        ),
        const SizedBox(height: Espaciado.s),
        EtiquetaPildora(texto: etiquetaCategoria(atractivo.categoria)),
        const SizedBox(height: Espaciado.m),
        ..._ubicacion(),
        _Seccion(
          titulo: kTituloHistoria,
          texto: atractivo.descripcionHistorica,
        ),
        if (atractivo.descripcionCultural.isNotEmpty)
          _Seccion(
            titulo: kTituloCultura,
            texto: atractivo.descripcionCultural,
          ),
        if (datosClave.isNotEmpty) ...[
          const _Titulo(kTituloDatosClave),
          ListaPuntos(elementos: datosClave),
        ],
        const _Titulo(kTituloNarracion),
        controlesNarracion,
        if (atractivo.textoNarracion.isNotEmpty) ...[
          const SizedBox(height: Espaciado.m),
          Text(atractivo.textoNarracion, style: tema.textTheme.bodyLarge),
        ],
        const SizedBox(height: Espaciado.l),
        acciones,
      ],
    );
  }

  List<Widget> _ubicacion() {
    final direccion = atractivo.direccion;
    return [
      if (direccion != null && direccion.isNotEmpty)
        FilaIconoTexto(icono: Icons.place, texto: direccion),
      const SizedBox(height: Espaciado.xs),
      FilaIconoTexto(
        icono: Icons.my_location,
        texto: textoCoordenadas(
          atractivo.ubicacion.latitud,
          atractivo.ubicacion.longitud,
        ),
      ),
    ];
  }
}

class _Titulo extends StatelessWidget {
  const _Titulo(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: Espaciado.l, bottom: Espaciado.s),
      child: Semantics(
        header: true,
        child: Text(texto, style: Theme.of(context).textTheme.titleLarge),
      ),
    );
  }
}

class _Seccion extends StatelessWidget {
  const _Seccion({required this.titulo, required this.texto});

  final String titulo;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Titulo(titulo),
        Text(texto, style: Theme.of(context).textTheme.bodyLarge),
      ],
    );
  }
}
