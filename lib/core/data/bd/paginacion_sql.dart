import 'package:smart_tourism_ar/core/domain/value_objects/pagina.dart';

/// Tamaño máximo de página (docs/03, sección 3.1: límite 50).
const int kLimiteMaximoPagina = 50;

/// Cursor por posición `(fecha, id)` para listados ordenados de más reciente
/// a más antiguo (paginación por clave, estable ante inserciones).
typedef CursorFechaId = ({String fecha, String id});

const String _separador = '|';

String codificarCursor(String fecha, String id) => '$fecha$_separador$id';

/// Lanza `FormatException` si el cursor está mal formado.
CursorFechaId decodificarCursor(String cursor) {
  final posicion = cursor.indexOf(_separador);
  if (posicion <= 0 || posicion == cursor.length - 1) {
    throw FormatException('Cursor inválido', cursor);
  }
  return (
    fecha: cursor.substring(0, posicion),
    id: cursor.substring(posicion + 1),
  );
}

/// Condición `WHERE` para las filas posteriores al cursor en un listado
/// `ORDER BY fecha DESC, id DESC`. Sus tres `?` se llenan con
/// [argumentosCursor].
String condicionDespuesDeCursor(String columnaFecha, String columnaId) =>
    '($columnaFecha < ? OR ($columnaFecha = ? AND $columnaId < ?))';

List<Object?> argumentosCursor(CursorFechaId cursor) => [
  cursor.fecha,
  cursor.fecha,
  cursor.id,
];

/// Acota el límite pedido a `1..kLimiteMaximoPagina`.
int normalizarLimite(int limite) => limite.clamp(1, kLimiteMaximoPagina);

/// Convierte `limite + 1` elementos consultados en una [Pagina]; el elemento
/// extra solo indica que hay más.
Pagina<T> armarPagina<T>(
  List<T> elementos,
  int limite,
  String Function(T) cursorDe,
) {
  if (elementos.length <= limite) return Pagina(elementos: elementos);
  final visibles = elementos.sublist(0, limite);
  return Pagina(elementos: visibles, cursorSiguiente: cursorDe(visibles.last));
}
