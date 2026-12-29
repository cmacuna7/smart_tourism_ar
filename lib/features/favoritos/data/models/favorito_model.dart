import 'package:smart_tourism_ar/core/data/bd/conversiones_sql.dart';
import 'package:smart_tourism_ar/core/data/bd/fechas_sqlite.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/core/data/firebase/conversiones_firestore.dart';
import 'package:smart_tourism_ar/features/favoritos/domain/entities/favorito.dart';

/// Mapeo `Favorito` a SQLite y al payload JSON de la cola.
abstract final class FavoritoModel {
  static Map<String, Object?> aMap(Favorito f) => {
    TablaFavorito.usuarioId: f.usuarioId,
    TablaFavorito.atractivoId: f.atractivoId,
    TablaFavorito.fechaUtc: fechaASql(f.fechaUtc),
  };

  static Favorito deMap(Map<String, Object?> fila) {
    return Favorito(
      usuarioId: fila.texto(TablaFavorito.usuarioId),
      atractivoId: fila.texto(TablaFavorito.atractivoId),
      fechaUtc: fila.fecha(TablaFavorito.fechaUtc),
    );
  }

  /// Payload de la cola; mismas claves que el documento de Firestore.
  static Map<String, Object?> aJson(Favorito f) => {
    'usuarioId': f.usuarioId,
    'atractivoId': f.atractivoId,
    'fechaUtc': fechaASql(f.fechaUtc),
  };

  /// Favorito del payload de la cola, validado contra el usuario de la entrada
  /// y el id de la entidad. `FormatException` si no es válido.
  static Favorito dePayload(
    String payload, {
    required String usuarioId,
    required String atractivoId,
  }) {
    final json = decodificarPayload(payload);
    if (json.texto('usuarioId') != usuarioId ||
        json.texto('atractivoId') != atractivoId) {
      throw const FormatException('El payload no coincide con la entrada');
    }
    return Favorito(
      usuarioId: usuarioId,
      atractivoId: atractivoId,
      fechaUtc: fechaDeSql(json.texto('fechaUtc')),
    );
  }

  /// Documento de Firestore (id del documento = `atractivoId`).
  static Map<String, Object?> aDocumento(Favorito f) => {
    'usuarioId': f.usuarioId,
    'atractivoId': f.atractivoId,
    'fechaUtc': aTimestamp(f.fechaUtc),
  };

  /// Fecha de un documento remoto de favorito. `FormatException` si falta.
  static DateTime fechaDeDocumento(Map<String, Object?> datos) =>
      datos.fechaTimestamp('fechaUtc');
}
