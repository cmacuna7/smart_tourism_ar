import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';

/// Operación de autenticación que produjo el fallo (cambia el mensaje de red).
enum AccionAuth { iniciarSesion, registrar }

/// Traduce un `Failure` a un texto de usuario, sin detalles internos. Las
/// credenciales inválidas usan un mensaje único que no revela si el correo
/// existe (RF-01-E05).
String mensajeDeFallo(Failure failure, AccionAuth accion) => switch (failure) {
  CredencialesInvalidasFailure() => kErrorCredencialesInvalidas,
  SinConexionFailure() =>
    accion == AccionAuth.iniciarSesion
        ? kErrorSinConexionLogin
        : kErrorSinConexionRegistro,
  UsuarioYaExisteFailure() => kErrorCorreoYaRegistrado,
  DemasiadosIntentosFailure() ||
  LimiteDeUsoFailure() => kErrorDemasiadosIntentos,
  TiempoAgotadoFailure() => kErrorTiempoAgotado,
  ValidacionFailure() => kErrorDatosInvalidos,
  _ => kErrorGenericoAuth,
};
