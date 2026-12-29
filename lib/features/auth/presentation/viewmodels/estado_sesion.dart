import 'package:smart_tourism_ar/features/auth/domain/entities/usuario.dart';

/// Estado de la sesión visto por la UI y por el router (RF-01-E08).
sealed class EstadoSesion {
  const EstadoSesion();
}

/// Aún no se sabe si hay sesión (arranque): el router muestra una espera, sin
/// parpadeo de la pantalla de acceso.
final class SesionCargando extends EstadoSesion {
  const SesionCargando();
}

final class SinSesion extends EstadoSesion {
  const SinSesion();
}

final class SesionIniciada extends EstadoSesion {
  const SesionIniciada(this.usuario);

  final Usuario usuario;
}
