/// Formato de fechas en SQLite: ISO-8601 UTC con milisegundos y sufijo `Z`
/// (`yyyy-MM-ddTHH:mm:ss.SSSZ`), de longitud fija para que el orden
/// lexicográfico sea cronológico (docs/03, sección 4).
String fechaASql(DateTime fecha) {
  if (!fecha.isUtc) {
    throw ArgumentError.value(fecha, 'fecha', 'Debe estar en UTC');
  }
  return DateTime.fromMillisecondsSinceEpoch(
    fecha.millisecondsSinceEpoch,
    isUtc: true,
  ).toIso8601String();
}

/// Interpreta una fecha guardada con [fechaASql].
DateTime fechaDeSql(String texto) {
  final fecha = DateTime.parse(texto);
  if (!fecha.isUtc) {
    throw FormatException('La fecha no está en UTC', texto);
  }
  return fecha;
}
