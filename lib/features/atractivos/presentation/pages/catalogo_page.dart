import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';
import 'package:smart_tourism_ar/core/ui/molecules/aviso_informativo.dart';
import 'package:smart_tourism_ar/core/ui/molecules/campo_busqueda.dart';
import 'package:smart_tourism_ar/core/ui/molecules/estado_vacio.dart';
import 'package:smart_tourism_ar/core/ui/organisms/estado_con_accion.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/etiquetas_atractivo.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/imagen_principal.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/organisms/tarjeta_atractivo.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/viewmodels/catalogo_viewmodel.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/viewmodels/estado_catalogo.dart';

/// Catálogo de atractivos (RF-02): búsqueda, lista, pull-to-refresh y los
/// estados de carga, vacío, error y sin conexión. [encabezado] se muestra
/// arriba del buscador (el saludo del inicio). La navegación a la ficha la
/// decide quien compone la página ([alAbrirAtractivo]).
class CatalogoPage extends ConsumerStatefulWidget {
  const CatalogoPage({
    required this.alAbrirAtractivo,
    this.encabezado,
    super.key,
  });

  final ValueChanged<String> alAbrirAtractivo;
  final Widget? encabezado;

  @override
  ConsumerState<CatalogoPage> createState() => _CatalogoPageState();
}

class _CatalogoPageState extends ConsumerState<CatalogoPage> {
  final TextEditingController _busqueda = TextEditingController();

  @override
  void dispose() {
    _busqueda.dispose();
    super.dispose();
  }

  void _limpiarBusqueda() {
    _busqueda.clear();
    _buscar('');
  }

  void _buscar(String texto) {
    ref.read(catalogoViewModelProvider.notifier).buscar(texto).ignore();
  }

  @override
  Widget build(BuildContext context) {
    final estado = ref.watch(catalogoViewModelProvider);
    final vm = ref.read(catalogoViewModelProvider.notifier);
    return RefreshIndicator(
      onRefresh: vm.refrescar,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.all(Espaciado.l),
            sliver: SliverList.list(
              children: [
                if (widget.encabezado != null) ...[
                  widget.encabezado!,
                  const SizedBox(height: Espaciado.l),
                ],
                Semantics(
                  header: true,
                  child: Text(
                    kTituloCatalogo,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
                const SizedBox(height: Espaciado.m),
                CampoBusqueda(
                  controlador: _busqueda,
                  etiqueta: kEtiquetaBuscarAtractivo,
                  alCambiar: _buscar,
                  alLimpiar: _limpiarBusqueda,
                ),
                const SizedBox(height: Espaciado.m),
              ],
            ),
          ),
          ..._cuerpo(estado, vm),
        ],
      ),
    );
  }

  List<Widget> _cuerpo(EstadoCatalogo estado, CatalogoViewModel vm) {
    return switch (estado) {
      CatalogoCargando() => [_Centrado(_cargando())],
      CatalogoConError() => [
        _Centrado(
          EstadoConAccion(
            icono: Icons.error_outline,
            titulo: kTituloErrorCatalogo,
            mensaje: kMensajeErrorCatalogo,
            textoAccion: kBotonReintentar,
            alAccionar: () => vm.reintentar().ignore(),
          ),
        ),
      ],
      CatalogoListo() => _lista(estado, vm),
    };
  }

  Widget _cargando() =>
      const CircularProgressIndicator(semanticsLabel: kCargandoCatalogo);

  List<Widget> _lista(CatalogoListo estado, CatalogoViewModel vm) {
    return [
      if (estado.aviso != null)
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            Espaciado.l,
            0,
            Espaciado.l,
            Espaciado.m,
          ),
          sliver: SliverToBoxAdapter(
            child: AvisoInformativo(mensaje: _textoAviso(estado.aviso!)),
          ),
        ),
      if (estado.atractivos.isEmpty)
        _Centrado(_vacio(estado, vm))
      else
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            Espaciado.l,
            0,
            Espaciado.l,
            Espaciado.l,
          ),
          sliver: SliverList.separated(
            itemCount: estado.atractivos.length,
            separatorBuilder: (_, _) => const SizedBox(height: Espaciado.m),
            itemBuilder: (_, indice) => _tarjeta(estado.atractivos[indice]),
          ),
        ),
    ];
  }

  Widget _vacio(CatalogoListo estado, CatalogoViewModel vm) {
    if (estado.hayBusqueda) {
      return const EstadoVacio(
        icono: Icons.search_off,
        titulo: kTituloSinResultados,
        mensaje: kMensajeSinResultados,
      );
    }
    final sinConexion = estado.aviso == AvisoCatalogo.sinConexion;
    return EstadoConAccion(
      icono: Icons.cloud_off,
      titulo: kTituloCatalogoVacio,
      mensaje: sinConexion
          ? kMensajeCatalogoVacioSinConexion
          : kMensajeCatalogoVacio,
      textoAccion: kBotonReintentar,
      alAccionar: () => vm.refrescar().ignore(),
    );
  }

  Widget _tarjeta(AtractivoTuristico atractivo) {
    final imagen = imagenPrincipal(atractivo);
    return TarjetaAtractivo(
      nombre: atractivo.nombre,
      categoria: etiquetaCategoria(atractivo.categoria),
      resumen: atractivo.descripcionHistorica,
      rutaAsset: imagen?.rutaAsset,
      url: imagen?.url,
      alPulsar: () => widget.alAbrirAtractivo(atractivo.id),
    );
  }

  String _textoAviso(AvisoCatalogo aviso) => switch (aviso) {
    AvisoCatalogo.sinConexion => kAvisoCatalogoSinConexion,
    AvisoCatalogo.noActualizado => kAvisoCatalogoNoActualizado,
  };
}

/// Sliver que centra un estado (carga, vacío, error) en el espacio restante.
class _Centrado extends StatelessWidget {
  const _Centrado(this.hijo);

  final Widget hijo;

  @override
  Widget build(BuildContext context) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(padding: const EdgeInsets.all(Espaciado.l), child: hijo),
      ),
    );
  }
}
