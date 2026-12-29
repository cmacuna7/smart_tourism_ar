import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:smart_tourism_ar/app/router/rutas.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/ui/organisms/barra_navegacion_flotante.dart';
import 'package:smart_tourism_ar/core/ui/templates/plantilla_con_barra.dart';

const List<DatosItemBarra> _items = [
  DatosItemBarra(icono: Icons.home, etiqueta: kNavInicio),
  DatosItemBarra(icono: Icons.map, etiqueta: kNavMapa),
  DatosItemBarra(
    icono: Icons.photo_camera,
    etiqueta: kNavReconocer,
    destacado: true,
  ),
  DatosItemBarra(icono: Icons.favorite, etiqueta: kNavVisitas),
  DatosItemBarra(icono: Icons.person, etiqueta: kNavPerfil),
];

/// Posición del botón central (Reconocer) en la barra.
final int kIndiceReconocer = _items.indexWhere((item) => item.destacado);

/// Índice de la barra que corresponde a una rama del shell (la barra tiene un
/// ítem más: el central, que no es una rama).
int indiceBarraDeRama(int rama) => rama < kIndiceReconocer ? rama : rama + 1;

/// Rama del shell que corresponde a un índice de la barra.
int ramaDeIndiceBarra(int indice) =>
    indice < kIndiceReconocer ? indice : indice - 1;

/// Estructura con la barra inferior: cada pestaña es una rama del
/// `StatefulShellRoute`; Reconocer abre su ruta propia fuera de la barra.
class NavegacionPrincipalPage extends StatelessWidget {
  const NavegacionPrincipalPage({required this.shell, super.key});

  final StatefulNavigationShell shell;

  void _seleccionar(BuildContext context, int indice) {
    if (indice == kIndiceReconocer) {
      unawaited(context.pushNamed(Rutas.reconocerNombre));
      return;
    }
    final rama = ramaDeIndiceBarra(indice);
    shell.goBranch(rama, initialLocation: rama == shell.currentIndex);
  }

  @override
  Widget build(BuildContext context) {
    return PlantillaConBarra(
      contenido: shell,
      barra: BarraNavegacionFlotante(
        items: _items,
        indiceSeleccionado: indiceBarraDeRama(shell.currentIndex),
        alSeleccionar: (indice) => _seleccionar(context, indice),
      ),
    );
  }
}
