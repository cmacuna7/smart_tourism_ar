import 'package:smart_tourism_ar/core/data/bd/conversiones_sql.dart';
import 'package:smart_tourism_ar/core/data/bd/fechas_sqlite.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/core/data/firebase/conversiones_firestore.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/entities/reconocimiento.dart';

/// Mapeo `Reconocimiento` a SQLite y al payload JSON de la cola.
abstract final class ReconocimientoModel {
  static Map<String, Object?> aMap(Reconocimiento r) => {
    TablaReconocimiento.id: r.id,
    TablaReconocimiento.usuarioId: r.usuarioId,
    TablaReconocimiento.atractivoId: r.atractivoId,
    TablaReconocimiento.etiqueta: r.etiqueta,
    TablaReconocimiento.confianza: r.confianza,
    TablaReconocimiento.umbralAplicado: r.umbralAplicado,
    TablaReconocimiento.versionModelo: r.versionModelo,
    TablaReconocimiento.fechaUtc: fechaASql(r.fechaUtc),
  };

  static Reconocimiento deMap(Map<String, Object?> fila) {
    return Reconocimiento(
      id: fila.texto(TablaReconocimiento.id),
      usuarioId: fila.texto(TablaReconocimiento.usuarioId),
      atractivoId: fila.texto(TablaReconocimiento.atractivoId),
      etiqueta: fila.texto(TablaReconocimiento.etiqueta),
      confianza: fila.real(TablaReconocimiento.confianza),
      umbralAplicado: fila.real(TablaReconocimiento.umbralAplicado),
      versionModelo: fila.texto(TablaReconocimiento.versionModelo),
      fechaUtc: fila.fecha(TablaReconocimiento.fechaUtc),
    );
  }

  /// Payload de la cola; mismas claves que el documento de Firestore
  /// (docs/03, sección 3.1).
  static Map<String, Object?> aJson(Reconocimiento r) => {
    'usuarioId': r.usuarioId,
    'atractivoId': r.atractivoId,
    'etiqueta': r.etiqueta,
    'confianza': r.confianza,
    'umbralAplicado': r.umbralAplicado,
    'versionModelo': r.versionModelo,
    'fechaUtc': fechaASql(r.fechaUtc),
  };

  /// Documento de Firestore a partir del payload de la cola (whitelist de
  /// campos, determinista). `FormatException` si no es válido.
  static Map<String, Object?> aDocumento(
    String payload, {
    required String usuarioId,
  }) {
    final json = decodificarPayload(payload);
    if (json.texto('usuarioId') != usuarioId) {
      throw const FormatException('usuarioId no coincide con la entrada');
    }
    return {
      'usuarioId': usuarioId,
      'atractivoId': json.texto('atractivoId'),
      'etiqueta': json.texto('etiqueta'),
      'confianza': json.real('confianza'),
      'umbralAplicado': json.real('umbralAplicado'),
      'versionModelo': json.texto('versionModelo'),
      'fechaUtc': timestampDePayload(json, 'fechaUtc'),
    };
  }
}
