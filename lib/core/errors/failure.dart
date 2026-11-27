import 'package:smart_tourism_ar/core/domain/value_objects/tipo_permiso.dart';

/// Error de dominio tipado. Las excepciones de librerías se capturan en `data`
/// y se traducen a un `Failure` (docs/03, sección 1). Dart puro.
sealed class Failure {
  const Failure(this.mensaje);

  /// Texto apto para el usuario, sin detalles internos.
  final String mensaje;
}

final class SinConexionFailure extends Failure {
  const SinConexionFailure() : super('Sin conexión a internet');
}

final class TiempoAgotadoFailure extends Failure {
  const TiempoAgotadoFailure() : super('La operación tardó demasiado');
}

final class ServicioNoDisponibleFailure extends Failure {
  const ServicioNoDisponibleFailure() : super('Servicio no disponible');
}

final class LimiteDeUsoFailure extends Failure {
  const LimiteDeUsoFailure() : super('Demasiadas solicitudes');
}

final class CredencialesInvalidasFailure extends Failure {
  const CredencialesInvalidasFailure()
    : super('Correo o contraseña incorrectos');
}

final class UsuarioYaExisteFailure extends Failure {
  const UsuarioYaExisteFailure() : super('Ya existe una cuenta con ese correo');
}

final class DemasiadosIntentosFailure extends Failure {
  const DemasiadosIntentosFailure()
    : super('Demasiados intentos, espera un momento');
}

final class ValidacionFailure extends Failure {
  const ValidacionFailure(this.errores) : super('Datos inválidos');

  /// Campo -> mensaje de error.
  final Map<String, String> errores;
}

final class NoAutorizadoFailure extends Failure {
  const NoAutorizadoFailure() : super('No tienes permisos para esta acción');
}

final class NoEncontradoFailure extends Failure {
  const NoEncontradoFailure() : super('No encontrado');
}

final class ConflictoFailure extends Failure {
  const ConflictoFailure()
    : super('El recurso cambió, recarga e intenta de nuevo');
}

final class PermisoDenegadoFailure extends Failure {
  const PermisoDenegadoFailure(this.permiso, {required this.permanente})
    : super('Permiso denegado');

  final TipoPermiso permiso;

  /// `true` cuando el usuario marcó "no volver a preguntar".
  final bool permanente;
}

final class UbicacionNoDisponibleFailure extends Failure {
  const UbicacionNoDisponibleFailure() : super('Ubicación no disponible');
}

final class ModeloNoDisponibleFailure extends Failure {
  const ModeloNoDisponibleFailure()
    : super('El reconocimiento no está disponible');
}

final class RutaNoEncontradaFailure extends Failure {
  const RutaNoEncontradaFailure() : super('No hay una ruta disponible');
}

/// Respuesta externa mal formada.
final class DatosInvalidosFailure extends Failure {
  const DatosInvalidosFailure() : super('Respuesta inválida del servicio');
}

final class AlmacenamientoFailure extends Failure {
  const AlmacenamientoFailure() : super('Error de almacenamiento local');
}

final class DesconocidoFailure extends Failure {
  const DesconocidoFailure() : super('Ocurrió un error inesperado');
}
