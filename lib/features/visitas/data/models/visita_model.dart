import 'package:smart_tourism_ar/core/data/bd/conversiones_sql.dart';
import 'package:smart_tourism_ar/core/data/bd/fechas_sqlite.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/core/data/firebase/conversiones_firestore.dart';
import 'package:smart_tourism_ar/features/visitas/domain/entities/visita.dart';

/// Mapeo `Visita` a SQLite y al payload JSON de la cola.
abstract final class VisitaModel {
  static Map<String, Object?> aMap(Visita v) => {
    TablaVisita.id: v.id,
    TablaVisita.usuarioId: v.usuarioId,
    TablaVisita.atractivoId: v.atractivoId,
    TablaVisita.fechaUtc: fechaASql(v.fechaUtc),
    TablaVisita.origen: enumASql(v.origen),
    TablaVisita.reconocimientoId: v.reconocimientoId,
  };

  static Visita deMap(Map<String, Object?> fila) {
    return Visita(
      id: fila.texto(TablaVisita.id),
      usuarioId: fila.texto(TablaVisita.usuarioId),
      atractivoId: fila.texto(TablaVisita.atractivoId),
      fechaUtc: fila.fecha(TablaVisita.fechaUtc),
      origen: enumDeSql(OrigenVisita.values, fila.texto(TablaVisita.origen)),
      reconocimientoId: fila.textoOpcional(TablaVisita.reconocimientoId),
    );
  }

  /// Payload de la cola; mismas claves que el documento de Firestore.
  static Map<String, Object?> aJson(Visita v) => {
    'usuarioId': v.usuarioId,
    'atractivoId': v.atractivoId,
    'fechaUtc': fechaASql(v.fechaUtc),
    'origen': enumASql(v.origen),
    if (v.reconocimientoId != null) 'reconocimientoId': v.reconocimientoId,
  };

  /// Documento de Firestore a partir del payload de la cola. Whitelist de
  /// campos, validada y determinista (mismo payload, mismo documento), para que
  /// el reintento sea idempotente. `FormatException` si no es válido.
  static Map<String, Object?> aDocumento(
    String payload, {
    required String usuarioId,
  }) {
    final json = decodificarPayload(payload);
    if (json.texto('usuarioId') != usuarioId) {
      throw const FormatException('usuarioId no coincide con la entrada');
    }
    final origen = enumDeSql(OrigenVisita.values, json.texto('origen'));
    return {
      'usuarioId': usuarioId,
      'atractivoId': json.texto('atractivoId'),
      'fechaUtc': timestampDePayload(json, 'fechaUtc'),
      'origen': enumASql(origen),
      'reconocimientoId': ?json.textoOpcional('reconocimientoId'),
    };
  }
}
