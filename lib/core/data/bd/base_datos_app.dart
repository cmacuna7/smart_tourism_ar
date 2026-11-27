import 'package:path/path.dart' as p;
import 'package:smart_tourism_ar/core/data/bd/esquema.dart';
import 'package:smart_tourism_ar/core/data/bd/migraciones.dart';
import 'package:sqflite/sqflite.dart';

/// Nombre del archivo de la base de datos de la app.
const String kNombreBaseDatos = 'smart_tourism_ar.db';

/// Apertura de la base SQLite con esquema versionado (ADR 0002, plan 5.5).
final class BaseDatosApp {
  const BaseDatosApp({
    this.version = kVersionEsquema,
    this.migraciones = migracionesApp,
  });

  final int version;
  final Map<int, Migracion> migraciones;

  /// Abre la base en el dispositivo con el `databaseFactory` global.
  Future<Database> abrirPorDefecto() async {
    final directorio = await getDatabasesPath();
    return abrir(databaseFactory, p.join(directorio, kNombreBaseDatos));
  }

  /// Abre (o crea) la base en [ruta] con la [fabrica] indicada. Permite usar
  /// `sqflite_common_ffi` y rutas en memoria en las pruebas.
  Future<Database> abrir(DatabaseFactory fabrica, String ruta) {
    return fabrica.openDatabase(
      ruta,
      options: OpenDatabaseOptions(
        version: version,
        onConfigure: _configurar,
        onCreate: _crear,
        onUpgrade: _actualizar,
        onDowngrade: _rechazarDowngrade,
      ),
    );
  }

  Future<void> _configurar(Database db) =>
      db.execute('PRAGMA foreign_keys = ON');

  /// Crea la versión 1 y la lleva a [version] con las migraciones.
  Future<void> _crear(Database db, int versionDestino) async {
    await crearEsquemaV1(db);
    await migrar(db, 1, versionDestino, migraciones);
  }

  Future<void> _actualizar(Database db, int anterior, int nueva) =>
      migrar(db, anterior, nueva, migraciones);

  Future<void> _rechazarDowngrade(Database db, int anterior, int nueva) {
    throw DowngradeNoSoportadoException(anterior, nueva);
  }
}

/// Crea tablas e índices de la versión 1, una sentencia por `execute`.
Future<void> crearEsquemaV1(DatabaseExecutor db) async {
  for (final sentencia in [...sentenciasEsquemaV1, ...sentenciasIndicesV1]) {
    await db.execute(sentencia);
  }
}
