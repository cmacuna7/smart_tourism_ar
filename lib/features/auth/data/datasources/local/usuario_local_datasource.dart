import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/features/auth/data/models/usuario_model.dart';
import 'package:smart_tourism_ar/features/auth/domain/entities/usuario.dart';
import 'package:sqflite/sqflite.dart';

/// Fila `usuario` local: ancla de los datos del usuario (`ON DELETE CASCADE`).
final class UsuarioLocalDataSource {
  const UsuarioLocalDataSource(this._db);

  final Database _db;

  /// Crea la fila o actualiza nombre y rol. Nunca `INSERT OR REPLACE`: el
  /// reemplazo borraría la fila y, por `CASCADE`, los datos del usuario.
  Future<void> guardar(Usuario usuario) {
    return _db.transaction((txn) async {
      final valores = UsuarioModel.aMap(usuario);
      final existentes = await txn.query(
        TablaUsuario.tabla,
        columns: [TablaUsuario.id],
        where: '${TablaUsuario.id} = ?',
        whereArgs: [usuario.id],
      );
      if (existentes.isEmpty) {
        await txn.insert(TablaUsuario.tabla, valores);
        return;
      }
      await txn.update(
        TablaUsuario.tabla,
        {
          TablaUsuario.nombre: usuario.nombre,
          TablaUsuario.rol: valores[TablaUsuario.rol],
        },
        where: '${TablaUsuario.id} = ?',
        whereArgs: [usuario.id],
      );
    });
  }

  Future<Usuario?> obtener(String id, {required String correo}) async {
    final filas = await _db.query(
      TablaUsuario.tabla,
      where: '${TablaUsuario.id} = ?',
      whereArgs: [id],
    );
    if (filas.isEmpty) return null;
    return UsuarioModel.deMap(filas.first, correo: correo);
  }

  /// Borra el usuario y, por `CASCADE`, todos sus datos locales (cierre de
  /// sesión, plan 5.4).
  Future<void> eliminar(String id) async {
    await _db.delete(
      TablaUsuario.tabla,
      where: '${TablaUsuario.id} = ?',
      whereArgs: [id],
    );
  }

  /// Limpieza defensiva: borra los usuarios distintos del actual (plan 5.4).
  Future<void> eliminarTodosExcepto(String idActual) async {
    await _db.delete(
      TablaUsuario.tabla,
      where: '${TablaUsuario.id} <> ?',
      whereArgs: [idActual],
    );
  }

  /// Borra todos los usuarios locales (arranque sin sesión, plan 5.4).
  Future<void> eliminarTodos() async {
    await _db.delete(TablaUsuario.tabla);
  }
}
