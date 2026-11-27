import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:sqflite/sqflite.dart';

/// Ejecuta una operación local y traduce las excepciones de SQLite y del
/// mapeo a `Failure` (plan 6.2): ninguna excepción cruza hacia `domain`.
Future<Resultado<T>> ejecutarLocal<T>(Future<T> Function() accion) async {
  try {
    return Exito(await accion());
  } on DatabaseException {
    return const Fallo(AlmacenamientoFailure());
  } on FormatException {
    return const Fallo(DatosInvalidosFailure());
  } on TypeError {
    return const Fallo(DatosInvalidosFailure());
  } on AssertionError {
    return const Fallo(DatosInvalidosFailure());
  }
}

/// Filas afectadas por la última sentencia de escritura de la conexión.
/// Úsese con el ejecutor de la transacción en curso (`txn`), nunca con `db`.
Future<int> filasAfectadas(DatabaseExecutor ejecutor) async {
  final filas = await ejecutor.rawQuery('SELECT changes() AS cambios');
  return filas.first['cambios']! as int;
}
