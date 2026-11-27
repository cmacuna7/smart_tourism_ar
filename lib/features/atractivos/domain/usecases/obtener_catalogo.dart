import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/repositories/atractivo_repository.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/value_objects/filtro_catalogo.dart';

/// Lista el catálogo desde la caché local (RF-02).
final class ObtenerCatalogo {
  const ObtenerCatalogo(this._repositorio);

  final AtractivoRepository _repositorio;

  Future<Resultado<List<AtractivoTuristico>>> call({
    FiltroCatalogo filtro = const FiltroCatalogo(),
  }) => _repositorio.obtenerCatalogo(filtro: filtro);
}
