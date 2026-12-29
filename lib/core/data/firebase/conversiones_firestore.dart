import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:smart_tourism_ar/core/data/bd/conversiones_sql.dart';
import 'package:smart_tourism_ar/core/data/bd/fechas_sqlite.dart';

/// Fecha UTC a `Timestamp` con precisión de milisegundos (determinista: un
/// reintento produce exactamente el mismo valor). Lanza `ArgumentError` si la
/// fecha no está en UTC.
Timestamp aTimestamp(DateTime fechaUtc) {
  if (!fechaUtc.isUtc) {
    throw ArgumentError.value(fechaUtc, 'fechaUtc', 'Debe estar en UTC');
  }
  return Timestamp.fromMillisecondsSinceEpoch(fechaUtc.millisecondsSinceEpoch);
}

/// `Timestamp` a fecha en UTC. Lanza `FormatException` si [valor] no es un
/// `Timestamp` (documento remoto malformado).
DateTime deTimestamp(Object? valor, String campo) {
  if (valor is! Timestamp) {
    throw FormatException('Campo "$campo" ausente o no es una fecha');
  }
  return DateTime.fromMillisecondsSinceEpoch(
    valor.millisecondsSinceEpoch,
    isUtc: true,
  );
}

/// Decodifica el payload JSON de la cola. Lanza `FormatException` si no es un
/// objeto JSON (el mensaje no incluye el contenido).
Map<String, Object?> decodificarPayload(String payload) {
  final Object? json;
  try {
    json = jsonDecode(payload);
  } on FormatException {
    throw const FormatException('Payload de cola no es JSON');
  }
  if (json is! Map<String, Object?>) {
    throw const FormatException('Payload de cola no es un objeto JSON');
  }
  return json;
}

/// Fecha ISO-8601 UTC del payload (`fechaASql`) a `Timestamp`.
Timestamp timestampDePayload(Map<String, Object?> json, String campo) =>
    aTimestamp(fechaDeSql(json.texto(campo)));

/// Lectura de fechas de un documento remoto (los demás campos usan las
/// lecturas tipadas de `FilaSql`, que también lanzan `FormatException`).
extension DocumentoRemoto on Map<String, Object?> {
  /// `Timestamp` del documento como fecha UTC.
  DateTime fechaTimestamp(String campo) => deTimestamp(this[campo], campo);
}
