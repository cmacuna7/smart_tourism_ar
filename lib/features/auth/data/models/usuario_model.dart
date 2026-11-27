import 'package:smart_tourism_ar/core/data/bd/conversiones_sql.dart';
import 'package:smart_tourism_ar/core/data/bd/fechas_sqlite.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/features/auth/domain/entities/usuario.dart';

/// Mapeo `Usuario` a SQLite. El correo no se guarda (S-15): al leer hay que
/// aportarlo desde la sesión de Auth.
abstract final class UsuarioModel {
  static Map<String, Object?> aMap(Usuario usuario) => {
    TablaUsuario.id: usuario.id,
    TablaUsuario.nombre: usuario.nombre,
    TablaUsuario.rol: enumASql(usuario.rol),
    TablaUsuario.fechaCreacionUtc: fechaASql(usuario.fechaCreacionUtc),
  };

  static Usuario deMap(Map<String, Object?> fila, {required String correo}) {
    return Usuario(
      id: fila.texto(TablaUsuario.id),
      nombre: fila.texto(TablaUsuario.nombre),
      correo: correo,
      rol: enumDeSql(RolUsuario.values, fila.texto(TablaUsuario.rol)),
      fechaCreacionUtc: fila.fecha(TablaUsuario.fechaCreacionUtc),
    );
  }
}
