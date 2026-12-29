import 'package:smart_tourism_ar/app/router/rutas.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/estado_sesion.dart';

/// Decide la redirección según la sesión (RF-01-E08). Devuelve `null` si la
/// ruta es válida para ese estado. Denegado por defecto: toda ruta que no sea
/// pública exige sesión.
///
/// - Cargando: espera en `/cargando` (sin parpadeo de login).
/// - Sin sesión: solo `/login` y `/registro`; el resto redirige a `/login`.
/// - Con sesión: `/login`, `/registro` y `/cargando` redirigen al inicio.
String? redirigirSegunSesion(EstadoSesion sesion, String ruta) {
  return switch (sesion) {
    SesionCargando() => ruta == Rutas.cargandoPath ? null : Rutas.cargandoPath,
    SinSesion() => Rutas.publicas.contains(ruta) ? null : Rutas.loginPath,
    SesionIniciada() => _paraSesionIniciada(ruta),
  };
}

String? _paraSesionIniciada(String ruta) {
  final esDeAcceso =
      Rutas.publicas.contains(ruta) || ruta == Rutas.cargandoPath;
  return esDeAcceso ? Rutas.inicioPath : null;
}
