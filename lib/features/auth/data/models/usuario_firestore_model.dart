import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:smart_tourism_ar/core/data/bd/conversiones_sql.dart';
import 'package:smart_tourism_ar/core/data/firebase/conversiones_firestore.dart';
import 'package:smart_tourism_ar/core/utils/validadores.dart';
import 'package:smart_tourism_ar/features/auth/domain/entities/usuario.dart';

/// Datos del perfil remoto `usuarios/{uid}` (el correo viene de Auth).
typedef PerfilRemoto = ({
  String nombre,
  RolUsuario rol,
  DateTime fechaCreacionUtc,
});

/// Mapeo `Usuario` a `usuarios/{uid}` (docs/03, sección 3.1).
abstract final class UsuarioFirestoreModel {
  /// Valida el documento remoto antes de construir nada. `FormatException`
  /// (sin valores) si el nombre, el rol o la fecha no son válidos.
  static PerfilRemoto deDocumento(Map<String, Object?> datos) {
    final nombre = datos.texto('nombre');
    if (nombre.trim().isEmpty || nombre.length > kLongitudMaximaNombre) {
      throw const FormatException('Nombre de perfil inválido');
    }
    return (
      nombre: nombre,
      rol: enumDeSql(RolUsuario.values, datos.texto('rol')),
      fechaCreacionUtc: datos.fechaTimestamp('fechaCreacionUtc'),
    );
  }

  /// Documento de creación: siempre `turista` y fecha del servidor (las
  /// reglas exigen ambos).
  static Map<String, Object?> aDocumentoCreacion({
    required String nombre,
    required String correo,
  }) => {
    'nombre': nombre,
    'correo': correo,
    'rol': enumASql(RolUsuario.turista),
    'fechaCreacionUtc': FieldValue.serverTimestamp(),
  };
}
