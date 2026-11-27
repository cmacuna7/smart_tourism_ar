import 'package:smart_tourism_ar/core/data/cola/cola_sincronizacion_local_datasource.dart';
import 'package:smart_tourism_ar/features/atractivos/data/datasources/local/atractivo_local_datasource.dart';
import 'package:smart_tourism_ar/features/atractivos/data/datasources/local/metadatos_sync_local_datasource.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';
import 'package:smart_tourism_ar/features/favoritos/data/datasources/local/favorito_local_datasource.dart';
import 'package:smart_tourism_ar/features/reconocimiento/data/datasources/local/reconocimiento_local_datasource.dart';
import 'package:smart_tourism_ar/features/rutas/data/datasources/local/ruta_cache_local_datasource.dart';
import 'package:smart_tourism_ar/features/visitas/data/datasources/local/visita_local_datasource.dart';
import 'package:sqflite/sqflite.dart';

import 'bd_prueba.dart';
import 'datos_prueba.dart';

/// Base en memoria con el esquema real y todos los datasources locales.
final class EntornoBd {
  EntornoBd._(this.db)
    : cola = ColaSincronizacionLocalDataSource(db),
      atractivos = AtractivoLocalDataSource(db),
      metadatos = MetadatosSyncLocalDataSource(db),
      rutas = RutaCacheLocalDataSource(db) {
    visitas = VisitaLocalDataSource(db, cola);
    favoritos = FavoritoLocalDataSource(db, cola);
    reconocimientos = ReconocimientoLocalDataSource(db, cola);
  }

  /// Envuelve una base ya abierta (por ejemplo, con migraciones o en archivo)
  /// sin sembrar nada.
  factory EntornoBd.sobre(Database db) => EntornoBd._(db);

  /// Crea el entorno con el usuario `u1` y, opcionalmente, atractivos.
  static Future<EntornoBd> crear({List<AtractivoTuristico>? atractivos}) async {
    final entorno = EntornoBd._(await abrirBdPrueba());
    await sembrarUsuario(entorno.db);
    await entorno.atractivos.aplicarLote(
      atractivos ?? [atractivoPrueba()],
      sincronizadoUtc: kAhoraPrueba,
    );
    return entorno;
  }

  final Database db;
  final ColaSincronizacionLocalDataSource cola;
  final AtractivoLocalDataSource atractivos;
  final MetadatosSyncLocalDataSource metadatos;
  final RutaCacheLocalDataSource rutas;
  late final VisitaLocalDataSource visitas;
  late final FavoritoLocalDataSource favoritos;
  late final ReconocimientoLocalDataSource reconocimientos;

  /// Filas de una tabla, para aserciones directas.
  Future<List<Map<String, Object?>>> filas(String tabla) => db.query(tabla);

  Future<void> cerrar() async {
    await cola.cerrar();
    await db.close();
  }
}
