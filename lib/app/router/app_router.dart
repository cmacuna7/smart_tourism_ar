import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:smart_tourism_ar/app/pages/inicio_page.dart';
import 'package:smart_tourism_ar/app/router/rutas.dart';

/// Construye el único `GoRouter` de la app. El `redirect` por sesión llega en F2.
GoRouter crearRouter() {
  return GoRouter(
    initialLocation: Rutas.inicioPath,
    routes: [
      GoRoute(
        path: Rutas.inicioPath,
        name: Rutas.inicioNombre,
        builder: (context, state) => const InicioPage(),
      ),
    ],
  );
}

/// Provider del router; se libera junto con el `ProviderScope`.
final routerProvider = Provider<GoRouter>((ref) {
  final router = crearRouter();
  ref.onDispose(router.dispose);
  return router;
});
