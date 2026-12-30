import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:smart_tourism_ar/app/pages/panel_inicio.dart';
import 'package:smart_tourism_ar/app/router/rutas.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/pages/catalogo_page.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/estado_sesion.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/sesion_dependencias.dart';

/// Inicio tras el login: saludo con el nombre del usuario y el catálogo de
/// atractivos. Esta página conoce las rutas; el catálogo no.
class InicioPage extends ConsumerWidget {
  const InicioPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sesion = ref.watch(sesionProvider);
    if (sesion is! SesionIniciada) return const SizedBox.shrink();
    return CatalogoPage(
      encabezado: PanelInicio(
        saludo: saludoUsuario(sesion.usuario.nombre),
        nombre: sesion.usuario.nombre,
        alReconocer: () => unawaited(context.pushNamed(Rutas.reconocerNombre)),
      ),
      alAbrirAtractivo: (id) => unawaited(
        context.pushNamed(Rutas.atractivoNombre, pathParameters: {'id': id}),
      ),
    );
  }
}
