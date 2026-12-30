import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/core/logging/registro.dart';

/// Ejecuta una acción de dominio y convierte una `Exception` inesperada en un
/// `DesconocidoFailure`, registrando solo su tipo (nunca el mensaje: podría
/// incluir correo o contraseña).
///
/// Los `Error` (fallos de programación como `StateError` o `TypeError`) NO se
/// capturan: se propagan para no ocultar defectos como si fueran fallos de
/// dominio.
Future<Resultado<T>> ejecutarSeguro<T>(
  Future<Resultado<T>> Function() accion,
  String evento,
) async {
  try {
    return await accion();
  } on Exception catch (error) {
    Registro.error(evento, campos: {'tipo': error.runtimeType.toString()});
    return const Fallo(DesconocidoFailure());
  }
}
