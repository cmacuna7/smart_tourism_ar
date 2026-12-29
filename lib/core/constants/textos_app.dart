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
const String kTituloExplorarPronto = 'Pronto podrás explorar';
const String kMensajeExplorarPronto =
    'El catálogo de atractivos de Quito llegará en la próxima versión.';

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
