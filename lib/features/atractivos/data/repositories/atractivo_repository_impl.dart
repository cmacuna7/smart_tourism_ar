import 'package:smart_tourism_ar/core/data/bd/ejecucion_local.dart';
import 'package:smart_tourism_ar/core/domain/puertos/reloj.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/atractivos/data/datasources/local/atractivo_local_datasource.dart';
import 'package:smart_tourism_ar/features/atractivos/data/datasources/local/metadatos_sync_local_datasource.dart';
import 'package:smart_tourism_ar/features/atractivos/data/datasources/remote/atractivo_remote_datasource.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/imagen_atractivo.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/repositories/atractivo_repository.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/value_objects/archivo_subida.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/value_objects/filtro_catalogo.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/value_objects/resumen_refresco.dart';

/// Margen aplicado al cursor para cubrir confirmaciones tardías (plan 5.3).
const Duration kMargenCursorCatalogo = Duration(minutes: 2);

/// Tope de lotes por refresco: un servidor defectuoso no debe mantener el
/// bucle indefinidamente. Lo que falte se recoge en el siguiente refresco.
const int kMaxLotesPorRefresco = 50;

typedef _PasoRefresco = ({
  ResumenRefresco resumen,
  int tamano,
  CursorCatalogo? ultimo,
});

/// Catálogo offline-first: lee siempre de SQLite y refresca de forma
/// incremental desde la fuente remota (plan 5.3).
final class AtractivoRepositoryImpl implements AtractivoRepository {
  const AtractivoRepositoryImpl(
    this._local,
    this._metadatos,
    this._remoto,
    this._reloj,
  );

  final AtractivoLocalDataSource _local;
  final MetadatosSyncLocalDataSource _metadatos;
  final AtractivoRemoteDataSource _remoto;
  final Reloj _reloj;

  @override
  Future<Resultado<List<AtractivoTuristico>>> obtenerCatalogo({
    FiltroCatalogo filtro = const FiltroCatalogo(),
  }) => ejecutarLocal(() => _local.obtenerCatalogo(filtro));

  @override
  Future<Resultado<AtractivoTuristico>> obtenerPorId(String id) =>
      _obtenerOFallar(() => _local.obtenerPorId(id));

  @override
  Future<Resultado<AtractivoTuristico>> obtenerPorEtiqueta(
    String etiquetaModelo,
  ) => _obtenerOFallar(() => _local.obtenerPorEtiqueta(etiquetaModelo));

  @override
  Future<Resultado<ResumenRefresco>> refrescarCatalogo() async {
    final cursor = await ejecutarLocal(
      () => _metadatos.leerFecha(kClaveCursorCatalogo),
    );
    return switch (cursor) {
      Fallo(:final failure) => Fallo(failure),
      Exito(:final valor) => _refrescarDesde(
        valor?.subtract(kMargenCursorCatalogo),
      ),
    };
  }

  @override
  Future<Resultado<AtractivoTuristico>> guardar(
    AtractivoTuristico atractivo,
  ) async {
    return _confirmarYGuardarLocal(await _remoto.guardar(atractivo));
  }

  @override
  Future<Resultado<void>> desactivar({
    required String id,
    required int versionEsperada,
  }) async {
    final respuesta = await _remoto.desactivar(
      id: id,
      versionEsperada: versionEsperada,
    );
    return _confirmarYGuardarLocal(respuesta);
  }

  /// Spark no incluye Firebase Storage (ADR 0005): las imágenes se declaran
  /// como `rutaAsset` o `url`, no se suben.
  @override
  Future<Resultado<ImagenAtractivo>> subirImagen({
    required String atractivoId,
    required ArchivoSubida archivo,
  }) async => const Fallo(ServicioNoDisponibleFailure());

  Future<Resultado<AtractivoTuristico>> _obtenerOFallar(
    Future<AtractivoTuristico?> Function() lectura,
  ) async {
    final resultado = await ejecutarLocal(lectura);
    return switch (resultado) {
      Fallo(:final failure) => Fallo(failure),
      Exito(valor: final atractivo?) => Exito(atractivo),
      Exito() => const Fallo(NoEncontradoFailure()),
    };
  }

  Future<Resultado<AtractivoTuristico>> _confirmarYGuardarLocal(
    Resultado<AtractivoTuristico> remoto,
  ) async {
    switch (remoto) {
      case Fallo(:final failure):
        return Fallo(failure);
      case Exito(:final valor):
        final local = await ejecutarLocal(
          () => _local.aplicarLote([valor], sincronizadoUtc: _reloj.ahoraUtc()),
        );
        return local.when<Resultado<AtractivoTuristico>>(
          exito: (_) => Exito(valor),
          fallo: Fallo.new,
        );
    }
  }

  /// Pide lotes hasta agotar el servidor; cada lote se aplica y avanza el
  /// cursor en su propia transacción corta, sin red dentro.
  Future<Resultado<ResumenRefresco>> _refrescarDesde(DateTime? desde) async {
    var total = const ResumenRefresco(
      nuevos: 0,
      actualizados: 0,
      desactivados: 0,
    );
    CursorCatalogo? despuesDe;
    for (var lotes = 0; lotes < kMaxLotesPorRefresco; lotes++) {
      final paso = await _pasoDeRefresco(desde, despuesDe);
      switch (paso) {
        case Fallo(:final failure):
          return Fallo(failure);
        case Exito(:final valor):
          total = _sumar(total, valor.resumen);
          final sinAvance = valor.ultimo == despuesDe;
          if (valor.tamano < kTamanoLoteCatalogo || sinAvance) {
            return Exito(total);
          }
          despuesDe = valor.ultimo;
      }
    }
    return Exito(total);
  }

  Future<Resultado<_PasoRefresco>> _pasoDeRefresco(
    DateTime? desde,
    CursorCatalogo? despuesDe,
  ) async {
    final lote = await _remoto.obtenerLote(
      desdeUtc: desde,
      despuesDe: despuesDe,
    );
    switch (lote) {
      case Fallo(:final failure):
        return Fallo(failure);
      case Exito(:final valor):
        final aplicado = await ejecutarLocal(
          () => _local.aplicarLote(
            valor,
            sincronizadoUtc: _reloj.ahoraUtc(),
            cursorUtc: _fechaMaxima(valor),
          ),
        );
        return aplicado.when<Resultado<_PasoRefresco>>(
          exito: (resumen) => Exito((
            resumen: resumen,
            tamano: valor.length,
            ultimo: valor.isEmpty
                ? null
                : (
                    fechaUtc: valor.last.fechaActualizacionUtc,
                    id: valor.last.id,
                  ),
          )),
          fallo: Fallo.new,
        );
    }
  }

  DateTime? _fechaMaxima(List<AtractivoTuristico> lote) {
    DateTime? maxima;
    for (final atractivo in lote) {
      final fecha = atractivo.fechaActualizacionUtc;
      if (maxima == null || fecha.isAfter(maxima)) maxima = fecha;
    }
    return maxima;
  }

  ResumenRefresco _sumar(ResumenRefresco a, ResumenRefresco b) =>
      ResumenRefresco(
        nuevos: a.nuevos + b.nuevos,
        actualizados: a.actualizados + b.actualizados,
        desactivados: a.desactivados + b.desactivados,
      );
}
