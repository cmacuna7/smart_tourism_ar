import 'package:smart_tourism_ar/core/data/bd/fechas_sqlite.dart';

/// Enum en snake_case para SQLite y Firestore (`sitioHistorico` pasa a
/// `sitio_historico`).
String enumASql(Enum valor) => valor.name.replaceAllMapped(
  RegExp('[A-Z]'),
  (coincidencia) => '_${coincidencia[0]!.toLowerCase()}',
);

/// Inversa de [enumASql]; lanza `FormatException` si el texto no existe.
T enumDeSql<T extends Enum>(List<T> valores, String texto) {
  for (final valor in valores) {
    if (enumASql(valor) == texto) return valor;
  }
  throw FormatException(
    'Valor desconocido para ${valores.first.runtimeType}',
    texto,
  );
}

/// Lectura tipada de una fila de SQLite. Lanza `FormatException` si falta la
/// columna o el tipo no coincide, para que el repositorio lo traduzca.
extension FilaSql on Map<String, Object?> {
  String texto(String columna) => _requerido<String>(columna);

  String? textoOpcional(String columna) => _opcional<String>(columna);

  int entero(String columna) => _requerido<int>(columna);

  double real(String columna) => _requerido<num>(columna).toDouble();

  bool booleano(String columna) => entero(columna) == 1;

  DateTime fecha(String columna) => fechaDeSql(texto(columna));

  T _requerido<T>(String columna) {
    final valor = this[columna];
    if (valor is! T) {
      throw FormatException('Columna "$columna" ausente o de tipo inválido');
    }
    return valor;
  }

  T? _opcional<T>(String columna) {
    final valor = this[columna];
    if (valor == null) return null;
    if (valor is! T) {
      throw FormatException('Columna "$columna" de tipo inválido');
    }
    return valor as T;
  }
}
