import 'package:sqflite/sqflite.dart';

/// Una migración de la versión N-1 a N. Corre dentro de la transacción de
/// `onUpgrade`/`onCreate`: no abre otra y usa siempre el ejecutor recibido.
typedef Migracion = Future<void> Function(DatabaseExecutor db);

/// Migraciones de la app por versión de destino (`2` = de la 1 a la 2).
/// Vacío mientras el esquema esté en la versión 1. Solo se permite *expand*:
/// columnas con `DEFAULT` o tablas nuevas (docs/03, sección 4.3). Las tablas de
/// datos de usuario nunca se descartan.
const Map<int, Migracion> migracionesApp = {};

/// Se lanza al abrir una base más nueva que la app (downgrade no soportado).
final class DowngradeNoSoportadoException implements Exception {
  const DowngradeNoSoportadoException(this.versionBase, this.versionApp);

  final int versionBase;
  final int versionApp;

  @override
  String toString() =>
      'DowngradeNoSoportadoException: base v$versionBase, app v$versionApp';
}

/// Se lanza si falta la migración de alguna versión intermedia.
final class MigracionFaltanteException implements Exception {
  const MigracionFaltanteException(this.version);

  final int version;

  @override
  String toString() => 'MigracionFaltanteException: falta la versión $version';
}

/// Aplica en orden las migraciones `(desde, hasta]`.
Future<void> migrar(
  DatabaseExecutor db,
  int desde,
  int hasta,
  Map<int, Migracion> migraciones,
) async {
  for (var version = desde + 1; version <= hasta; version++) {
    final migracion = migraciones[version];
    if (migracion == null) throw MigracionFaltanteException(version);
    await migracion(db);
  }
}
