enum RolUsuario { turista, administrador }

/// Turista autenticado o administrador (docs/03, sección 2).
/// No es `const` porque valida que la fecha esté en UTC.
final class Usuario {
  Usuario({
    required this.id,
    required this.nombre,
    required this.correo,
    required this.rol,
    required this.fechaCreacionUtc,
  }) : assert(id.isNotEmpty, 'El id es obligatorio'),
       assert(
         nombre.isNotEmpty && nombre.length <= 80,
         'El nombre debe tener entre 1 y 80 caracteres',
       ),
       assert(fechaCreacionUtc.isUtc, 'La fecha debe estar en UTC');

  /// uid de Firebase Auth.
  final String id;
  final String nombre;
  final String correo;
  final RolUsuario rol;
  final DateTime fechaCreacionUtc;
}
