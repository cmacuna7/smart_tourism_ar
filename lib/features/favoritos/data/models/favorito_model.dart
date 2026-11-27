import 'package:smart_tourism_ar/core/data/bd/conversiones_sql.dart';
import 'package:smart_tourism_ar/core/data/bd/fechas_sqlite.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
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
}
