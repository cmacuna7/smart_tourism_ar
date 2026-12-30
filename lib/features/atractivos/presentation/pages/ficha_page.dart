import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';
import 'package:smart_tourism_ar/core/ui/atoms/boton_circular.dart';
import 'package:smart_tourism_ar/core/ui/atoms/boton_principal.dart';
import 'package:smart_tourism_ar/core/ui/atoms/imagen_con_marcador.dart';
import 'package:smart_tourism_ar/core/ui/organisms/estado_con_accion.dart';
import 'package:smart_tourism_ar/core/ui/templates/plantilla_cabecera_hoja.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/imagen_principal.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/organisms/acciones_proximas.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/organisms/contenido_ficha.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/organisms/controles_narracion.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/viewmodels/estado_ficha.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/viewmodels/ficha_viewmodel.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/viewmodels/mensajes_narracion.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/viewmodels/narracion_viewmodel.dart';

/// Ficha de un atractivo (RF-02 y RF-05). Se abre desde SQLite, sin red. La
/// página mantiene viva la `NarracionViewModel(id)`: al salir se desecha y
/// detiene la voz (RF-05-E05). [alVolver] y [alIrAlCatalogo] los decide quien
/// compone la página (el router).
class FichaPage extends ConsumerWidget {
  const FichaPage({
    required this.id,
    required this.alVolver,
    required this.alIrAlCatalogo,
    super.key,
  });

  final String id;
  final VoidCallback alVolver;
  final VoidCallback alIrAlCatalogo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (ref.watch(fichaViewModelProvider(id))) {
      FichaCargando() => _Sencilla(
        alVolver: alVolver,
        hijo: const CircularProgressIndicator(semanticsLabel: kCargandoFicha),
      ),
      FichaNoEncontrada() => _Sencilla(
        alVolver: alVolver,
        hijo: EstadoConAccion(
          icono: Icons.search_off,
          titulo: kTituloAtractivoNoEncontrado,
          mensaje: kMensajeAtractivoNoEncontrado,
          textoAccion: kBotonVolverAlCatalogo,
          alAccionar: alIrAlCatalogo,
        ),
      ),
      FichaConError() => _Sencilla(
        alVolver: alVolver,
        hijo: EstadoConAccion(
          icono: Icons.error_outline,
          titulo: kTituloErrorFicha,
          mensaje: kMensajeErrorFicha,
          textoAccion: kBotonReintentar,
          alAccionar: () => ref
              .read(fichaViewModelProvider(id).notifier)
              .reintentar()
              .ignore(),
        ),
      ),
      FichaLista(:final atractivo) => _FichaCargada(
        atractivo: atractivo,
        alVolver: alVolver,
      ),
    };
  }
}

/// Pantalla simple (carga, no encontrado, error) con botón de volver.
class _Sencilla extends StatelessWidget {
  const _Sencilla({required this.alVolver, required this.hijo});

  final VoidCallback alVolver;
  final Widget hijo;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: BotonCircular(
          icono: Icons.arrow_back,
          etiqueta: kEtiquetaAtras,
          alPulsar: alVolver,
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Espaciado.l),
            child: hijo,
          ),
        ),
      ),
    );
  }
}

class _FichaCargada extends ConsumerWidget {
  const _FichaCargada({required this.atractivo, required this.alVolver});

  final AtractivoTuristico atractivo;
  final VoidCallback alVolver;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final narracion = ref.watch(narracionViewModelProvider(atractivo.id));
    final vm = ref.read(narracionViewModelProvider(atractivo.id).notifier);
    final imagen = imagenPrincipal(atractivo);
    final aviso = narracion.aviso;
    return PlantillaCabeceraHoja(
      imagen: ImagenConMarcador(
        descripcion: descripcionFotoAtractivo(atractivo.nombre),
        rutaAsset: imagen?.rutaAsset,
        url: imagen?.url,
        anchoDecodificacion: kAnchoDecodificacionCabecera,
      ),
      botonesSuperiores: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          BotonCircular(
            icono: Icons.arrow_back,
            etiqueta: kEtiquetaAtras,
            alPulsar: alVolver,
          ),
          const BotonCircular(
            icono: Icons.favorite_border,
            etiqueta: kEtiquetaFavorito,
            pista: kHintDisponibleProximamente,
            alPulsar: null,
          ),
        ],
      ),
      contenido: ContenidoFicha(
        atractivo: atractivo,
        acciones: const AccionesProximas(),
        controlesNarracion: ControlesNarracion(
          fase: narracion.fase,
          hayTexto: atractivo.textoNarracion.trim().isNotEmpty,
          aviso: aviso == null ? null : mensajeAvisoNarracion(aviso),
          alEscuchar: () => vm.reproducir(atractivo.textoNarracion).ignore(),
          alPausar: () => vm.pausar().ignore(),
          alReanudar: () => vm.reanudar().ignore(),
          alDetener: () => vm.detener().ignore(),
        ),
      ),
      barraAccion: Semantics(
        hint: kHintDisponibleProximamente,
        child: const BotonPrincipal(texto: kBotonVerEnAr, onPressed: null),
      ),
    );
  }
}
