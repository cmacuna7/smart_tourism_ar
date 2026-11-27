/// Validadores de entrada de dominio. Devuelven el mensaje de error o `null`
/// si el valor es válido. Dart puro.
const int kLongitudMaximaNombre = 80;
const int kLongitudMinimaContrasena = 8;

final RegExp _patronCorreo = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

String? validarNombreUsuario(String nombre) {
  final limpio = nombre.trim();
  if (limpio.isEmpty) return 'El nombre es obligatorio';
  if (limpio.length > kLongitudMaximaNombre) {
    return 'El nombre admite hasta $kLongitudMaximaNombre caracteres';
  }
  return null;
}

String? validarCorreo(String correo) {
  if (correo.trim().isEmpty) return 'El correo es obligatorio';
  if (!_patronCorreo.hasMatch(correo.trim())) return 'Correo no válido';
  return null;
}

String? validarContrasenaNueva(String contrasena) {
  if (contrasena.length < kLongitudMinimaContrasena) {
    return 'La contraseña requiere al menos $kLongitudMinimaContrasena '
        'caracteres';
  }
  return null;
}

String? validarContrasenaPresente(String contrasena) =>
    contrasena.isEmpty ? 'La contraseña es obligatoria' : null;

/// Reúne los errores no nulos por campo.
Map<String, String> reunirErrores(Map<String, String?> porCampo) => {
  for (final entrada in porCampo.entries)
    if (entrada.value != null) entrada.key: entrada.value!,
};
