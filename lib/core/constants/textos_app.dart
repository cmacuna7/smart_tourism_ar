/// Nombre público de la aplicación.
const String kNombreApp = 'Smart Tourism AR';

/// Lema mostrado en la pantalla de arranque.
const String kLemaApp = 'Descubre el patrimonio con realidad aumentada';

/// Mensaje cuando la app no puede iniciar (Firebase o base local). No incluye
/// detalles técnicos.
const String kMensajeErrorArranque =
    'No se pudo iniciar la aplicación. Cierra y vuelve a abrirla.';

// --- Autenticación (RF-01) ---

const String kTituloIniciarSesion = 'Bienvenido de nuevo';
const String kSubtituloIniciarSesion = 'Inicia sesión para seguir explorando';
const String kTituloRegistro = 'Crea tu cuenta';
const String kSubtituloRegistro = 'Descubre el patrimonio a tu alrededor';

const String kEtiquetaNombre = 'Nombre';
const String kEtiquetaCorreo = 'Correo electrónico';
const String kEtiquetaContrasena = 'Contraseña';
const String kEtiquetaConfirmarContrasena = 'Confirmar contraseña';

const String kBotonIniciarSesion = 'Iniciar sesión';
const String kBotonRegistrarse = 'Crear cuenta';
const String kEnlaceIrARegistro = '¿No tienes cuenta? Regístrate';
const String kEnlaceIrAIniciarSesion = '¿Ya tienes cuenta? Inicia sesión';

const String kMostrarContrasena = 'Mostrar contraseña';
const String kOcultarContrasena = 'Ocultar contraseña';
const String kEnviandoDatos = 'Enviando datos';

const String kErrorConfirmacionVacia = 'Confirma tu contraseña';
const String kErrorContrasenasDistintas = 'Las contraseñas no coinciden';

// Mensajes de error de dominio traducidos para el usuario (sin detalles
// internos). Las credenciales inválidas usan un mensaje único (RF-01-E05).
const String kErrorCredencialesInvalidas = 'Correo o contraseña incorrectos';
const String kErrorSinConexionLogin =
    'Necesitas conexión para iniciar sesión por primera vez';
const String kErrorSinConexionRegistro = 'Necesitas conexión para registrarte';
const String kErrorCorreoYaRegistrado = 'Ya existe una cuenta con ese correo';
const String kErrorDemasiadosIntentos =
    'Demasiados intentos, espera un momento';
const String kErrorTiempoAgotado =
    'La operación tardó demasiado. Inténtalo de nuevo';
const String kErrorDatosInvalidos = 'Revisa los datos ingresados';
const String kErrorGenericoAuth =
    'No se pudo completar la operación. Inténtalo de nuevo';

// --- Sesión y navegación ---

const String kCargandoSesion = 'Cargando tu sesión';

const String kSaludoHola = 'Hola';

/// Saludo de la pantalla de inicio, p. ej. "Hola, Ana".
String saludoUsuario(String nombre) => '$kSaludoHola, $nombre';

const String kSubtituloInicio = '¿Qué lugar descubrimos hoy?';
const String kBotonReconocerAtractivo = 'Reconocer un atractivo';

const String kNavInicio = 'Inicio';
const String kNavMapa = 'Mapa';
const String kNavReconocer = 'Reconocer';
const String kNavVisitas = 'Visitas';
const String kNavPerfil = 'Perfil';
const String kEtiquetaBarraNavegacion = 'Navegación principal';

const String kTituloRutaNoEncontrada = 'Página no disponible';
const String kMensajeRutaNoEncontrada =
    'No encontramos lo que buscas. Vuelve al inicio para continuar.';
const String kBotonIrAlInicio = 'Ir al inicio';

const String kTituloProximamente = 'Próximamente';
const String kMensajeProximamente =
    'Estamos preparando esta sección. Vuelve pronto.';

// --- Perfil y cierre de sesión (RF-01-E09) ---

const String kBotonCerrarSesion = 'Cerrar sesión';
const String kCerrandoSesion = 'Cerrando sesión';
const String kTituloPendientesDialogo = 'Hay datos sin sincronizar';
const String kBotonCancelar = 'Cancelar';
const String kBotonDescartarYCerrar = 'Descartar y cerrar sesión';
const String kErrorCerrarSesion =
    'No se pudo cerrar la sesión. Inténtalo de nuevo';
const String kTituloNoSeComprobo = 'No se pudo comprobar lo pendiente';
const String kMensajeNoSeComprobo =
    '¿Cerrar de todos modos? Lo que no se haya sincronizado podría perderse.';
const String kBotonCerrarDeTodosModos = 'Cerrar de todos modos';

/// Mensaje del diálogo de pendientes según la cantidad (singular o plural).
String mensajePendientesDialogo(int cantidad) {
  final operaciones = cantidad == 1
      ? '1 operación sin sincronizar'
      : '$cantidad operaciones sin sincronizar';
  return 'Tienes $operaciones. Si cierras sesión ahora se perderán. '
      'Conéctate a internet para sincronizarlas o descártalas.';
}

// --- Catálogo (RF-02) ---

const String kTituloCatalogo = 'Atractivos de Quito';
const String kEtiquetaBuscarAtractivo = 'Buscar por nombre';
const String kLimpiarBusqueda = 'Borrar búsqueda';
const String kCargandoCatalogo = 'Cargando atractivos';
const String kBotonReintentar = 'Reintentar';
const String kHintAbrirFicha = 'Abre la ficha del atractivo';

const String kTituloSinResultados = 'Sin resultados';
const String kMensajeSinResultados = 'Prueba con otro nombre.';

const String kTituloCatalogoVacio = 'Aún no hay atractivos';
const String kMensajeCatalogoVacioSinConexion =
    'Conéctate para descargar el catálogo por primera vez';
const String kMensajeCatalogoVacio =
    'Todavía no hay atractivos disponibles. Inténtalo de nuevo más tarde.';

const String kTituloErrorCatalogo = 'No se pudo cargar el catálogo';
const String kMensajeErrorCatalogo =
    'Ocurrió un problema al leer los datos guardados. Inténtalo de nuevo.';

const String kAvisoCatalogoSinConexion =
    'Sin conexión: mostrando datos guardados';
const String kAvisoCatalogoNoActualizado =
    'No se pudo actualizar, mostrando datos guardados';

const String kCategoriaMonumento = 'Monumento';
const String kCategoriaSitioHistorico = 'Sitio histórico';
const String kCategoriaMuseo = 'Museo';
const String kCategoriaNaturaleza = 'Naturaleza';
const String kCategoriaOtro = 'Otro';

/// Descripción accesible de la foto de un atractivo.
String descripcionFotoAtractivo(String nombre) => 'Foto de $nombre';

// --- Ficha del atractivo (RF-02) ---

const String kCargandoFicha = 'Cargando la ficha';
const String kEtiquetaAtras = 'Volver';
const String kTituloHistoria = 'Historia';
const String kTituloCultura = 'Cultura';
const String kTituloDatosClave = 'Datos clave';
const String kTituloUbicacion = 'Ubicación';

/// Coordenadas legibles, p. ej. "Coordenadas: -0.2150, -78.5075".
String textoCoordenadas(double latitud, double longitud) =>
    'Coordenadas: ${latitud.toStringAsFixed(4)}, '
    '${longitud.toStringAsFixed(4)}';

const String kBotonVerEnAr = 'Ver en AR';
const String kBotonComoLlegar = 'Cómo llegar';
const String kBotonMarcarVisitado = 'Marcar como visitado';
const String kEtiquetaFavorito = 'Añadir a favoritos';
const String kHintDisponibleProximamente = 'Disponible próximamente';
const String kAvisoAccionesProximas =
    'Ver en AR, cómo llegar, visitas y favoritos estarán disponibles '
    'próximamente.';

const String kTituloAtractivoNoEncontrado = 'Atractivo no encontrado';
const String kMensajeAtractivoNoEncontrado =
    'Este atractivo no existe o ya no está disponible.';
const String kBotonVolverAlCatalogo = 'Volver al catálogo';
const String kTituloErrorFicha = 'No se pudo abrir la ficha';
const String kMensajeErrorFicha =
    'Ocurrió un problema al leer los datos guardados. Inténtalo de nuevo.';

// --- Narración por voz (RF-05) ---

const String kTituloNarracion = 'Narración';
const String kEtiquetaControlesNarracion = 'Controles de narración';
const String kBotonEscuchar = 'Escuchar';
const String kBotonPausar = 'Pausar';
const String kBotonReanudar = 'Reanudar';
const String kBotonDetener = 'Detener';
const String kEstadoNarrando = 'Narrando';
const String kEstadoNarracionPausada = 'Narración en pausa';
const String kNarracionNoDisponible =
    'Este atractivo no tiene narración disponible.';
const String kAvisoSinVoz =
    'No hay voz en español instalada en este dispositivo';
const String kAvisoSinMotorVoz =
    'Este dispositivo no tiene un motor de voz disponible';
const String kAvisoErrorNarracion = 'No se pudo reproducir la narración';
const String kAvisoPausaNoDisponible =
    'La pausa no está disponible en este dispositivo. Se detuvo la narración.';
