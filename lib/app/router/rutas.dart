/// Constantes de path y nombre de las rutas de la aplicación.
abstract final class Rutas {
  /// Pantalla de espera mientras se resuelve la sesión.
  static const String cargandoPath = '/cargando';
  static const String cargandoNombre = 'cargando';

  static const String loginPath = '/login';
  static const String loginNombre = 'login';

  static const String registroPath = '/registro';
  static const String registroNombre = 'registro';

  /// Inicio: primera pestaña de la barra inferior.
  static const String inicioPath = '/';
  static const String inicioNombre = 'inicio';

  static const String mapaPath = '/mapa';
  static const String mapaNombre = 'mapa';

  static const String visitasPath = '/visitas';
  static const String visitasNombre = 'visitas';

  static const String perfilPath = '/perfil';
  static const String perfilNombre = 'perfil';

  /// Reconocimiento: ruta propia, fuera de la barra (plan 4.4).
  static const String reconocerPath = '/reconocer';
  static const String reconocerNombre = 'reconocer';

  /// Ficha de un atractivo: ruta propia fuera de la barra, con el id por path
  /// (sobrevive a un reinicio; nunca se pasa el objeto en `extra`).
  static const String atractivoPath = '/atractivo/:id';
  static const String atractivoNombre = 'atractivo';

  /// Rutas accesibles sin sesión. Todo lo demás está protegido por defecto.
  static const Set<String> publicas = {loginPath, registroPath};
}
