import 'package:smart_tourism_ar/core/data/bd/base_datos_app.dart';
import 'package:smart_tourism_ar/features/auth/data/datasources/local/usuario_local_datasource.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'datos_prueba.dart';

/// Abre una base SQLite en memoria con el esquema real (FFI).
Future<Database> abrirBdPrueba({
  BaseDatosApp base = const BaseDatosApp(),
}) async {
  sqfliteFfiInit();
  return base.abrir(databaseFactoryFfi, inMemoryDatabasePath);
}

/// Inserta la fila `usuario` necesaria para las claves foráneas.
Future<void> sembrarUsuario(Database db, {String id = 'u1'}) =>
    UsuarioLocalDataSource(db).guardar(usuarioPrueba(id: id));
