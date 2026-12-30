import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:smart_tourism_ar/app/pages/cargando_sesion_page.dart';
import 'package:smart_tourism_ar/app/pages/inicio_page.dart';
import 'package:smart_tourism_ar/app/pages/navegacion_principal_page.dart';
import 'package:smart_tourism_ar/app/pages/proximamente_page.dart';
import 'package:smart_tourism_ar/app/pages/ruta_no_encontrada_page.dart';
import 'package:smart_tourism_ar/app/router/redireccion_sesion.dart';
import 'package:smart_tourism_ar/app/router/rutas.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/pages/ficha_page.dart';
import 'package:smart_tourism_ar/features/auth/presentation/pages/inicio_sesion_page.dart';
import 'package:smart_tourism_ar/features/auth/presentation/pages/perfil_page.dart';
import 'package:smart_tourism_ar/features/auth/presentation/pages/registro_page.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/estado_sesion.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/sesion_dependencias.dart';

/// Construye el único `GoRouter` de la app. [sesion] alimenta tanto el
/// `redirect` como el `refreshListenable`: al cambiar la sesión se reevalúa la
/// ruta actual (RF-01-E08).
GoRouter crearRouter({required ValueListenable<EstadoSesion> sesion}) {
  return GoRouter(
    initialLocation: Rutas.inicioPath,
    refreshListenable: sesion,
    errorBuilder: (context, state) => const RutaNoEncontradaPage(),
    redirect: (context, state) =>
        redirigirSegunSesion(sesion.value, state.uri.path),
    routes: [
      GoRoute(
        path: Rutas.cargandoPath,
        name: Rutas.cargandoNombre,
        builder: (context, state) => const CargandoSesionPage(),
      ),
      GoRoute(
        path: Rutas.loginPath,
        name: Rutas.loginNombre,
        builder: (context, state) => const InicioSesionPage(),
      ),
      GoRoute(
        path: Rutas.registroPath,
        name: Rutas.registroNombre,
        builder: (context, state) => const RegistroPage(),
      ),
      GoRoute(
        path: Rutas.reconocerPath,
        name: Rutas.reconocerNombre,
        builder: (context, state) => const ProximamentePage(
          icono: Icons.photo_camera,
          tituloAppBar: kNavReconocer,
        ),
      ),
      GoRoute(
        path: Rutas.atractivoPath,
        name: Rutas.atractivoNombre,
        builder: (context, state) => FichaPage(
          id: state.pathParameters['id'] ?? '',
          alVolver: () => _volver(context),
          alIrAlCatalogo: () => context.go(Rutas.inicioPath),
        ),
      ),
      _navegacionPrincipal(),
    ],
  );
}

/// Atrás; si no hay pantalla anterior (enlace directo), va al inicio.
void _volver(BuildContext context) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go(Rutas.inicioPath);
  }
}

StatefulShellRoute _navegacionPrincipal() {
  return StatefulShellRoute.indexedStack(
    builder: (context, state, shell) => NavegacionPrincipalPage(shell: shell),
    branches: [
      _rama(Rutas.inicioPath, Rutas.inicioNombre, const InicioPage()),
      _rama(
        Rutas.mapaPath,
        Rutas.mapaNombre,
        const ProximamentePage(icono: Icons.map),
      ),
      _rama(
        Rutas.visitasPath,
        Rutas.visitasNombre,
        const ProximamentePage(icono: Icons.favorite),
      ),
      _rama(Rutas.perfilPath, Rutas.perfilNombre, const PerfilPage()),
    ],
  );
}

StatefulShellBranch _rama(String path, String nombre, Widget pagina) {
  return StatefulShellBranch(
    routes: [
      GoRoute(path: path, name: nombre, builder: (context, state) => pagina),
    ],
  );
}

/// Provider del router. Se crea una sola vez: la sesión llega por un
/// `ValueNotifier` que actualiza `ref.listen`, de modo que un cambio de sesión
/// no reconstruye el router ni pierde la pila de navegación.
final routerProvider = Provider<GoRouter>((ref) {
  final sesion = ValueNotifier<EstadoSesion>(ref.read(sesionProvider));
  ref.listen(sesionProvider, (_, nueva) => sesion.value = nueva);
  final router = crearRouter(sesion: sesion);
  ref.onDispose(() {
    router.dispose();
    sesion.dispose();
  });
  return router;
});
