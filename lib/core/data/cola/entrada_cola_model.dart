import 'package:smart_tourism_ar/core/data/bd/conversiones_sql.dart';
import 'package:smart_tourism_ar/core/data/bd/fechas_sqlite.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/tipo_entidad_sync.dart';

enum OperacionSync { crear, eliminar }

enum EstadoCola { pendiente, enProceso, fallida }

/// Fila de `cola_sincronizacion`. Es un detalle de `data`: no se expone a
/// `presentation` (docs/03, sección 7).
final class EntradaColaModel {
  const EntradaColaModel({
    required this.usuarioId,
    required this.entidad,
    required this.entidadId,
    required this.operacion,
    required this.payload,
    required this.proximoIntentoUtc,
    required this.fechaCreacionUtc,
    this.id,
    this.intentos = 0,
    this.estado = EstadoCola.pendiente,
    this.ultimoError,
  });

  factory EntradaColaModel.deMap(Map<String, Object?> fila) {
    return EntradaColaModel(
      id: fila.entero(TablaCola.id),
      usuarioId: fila.texto(TablaCola.usuarioId),
      entidad: enumDeSql(TipoEntidadSync.values, fila.texto(TablaCola.entidad)),
      entidadId: fila.texto(TablaCola.entidadId),
      operacion: enumDeSql(
        OperacionSync.values,
        fila.texto(TablaCola.operacion),
      ),
      payload: fila.texto(TablaCola.payload),
      intentos: fila.entero(TablaCola.intentos),
      proximoIntentoUtc: fila.fecha(TablaCola.proximoIntentoUtc),
      estado: enumDeSql(EstadoCola.values, fila.texto(TablaCola.estado)),
      ultimoError: fila.textoOpcional(TablaCola.ultimoError),
      fechaCreacionUtc: fila.fecha(TablaCola.fechaCreacionUtc),
    );
  }

  /// `null` hasta que SQLite asigna el `AUTOINCREMENT`.
  final int? id;
  final String usuarioId;
  final TipoEntidadSync entidad;
  final String entidadId;
  final OperacionSync operacion;

  /// JSON con los datos de la operación (incluye `fechaUtc`).
  final String payload;
  final int intentos;
  final DateTime proximoIntentoUtc;
  final EstadoCola estado;
  final String? ultimoError;
  final DateTime fechaCreacionUtc;

  Map<String, Object?> aMap() => {
    TablaCola.usuarioId: usuarioId,
    TablaCola.entidad: enumASql(entidad),
    TablaCola.entidadId: entidadId,
    TablaCola.operacion: enumASql(operacion),
    TablaCola.payload: payload,
    TablaCola.intentos: intentos,
    TablaCola.proximoIntentoUtc: fechaASql(proximoIntentoUtc),
    TablaCola.estado: enumASql(estado),
    TablaCola.ultimoError: ultimoError,
    TablaCola.fechaCreacionUtc: fechaASql(fechaCreacionUtc),
  };
}
