import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/repositories/atractivo_repository.dart';

/// Obtiene la ficha de un atractivo desde la caché local (RF-02).
final class ObtenerAtractivo {
  const ObtenerAtractivo(this._repositorio);

  final AtractivoRepository _repositorio;

  Future<Resultado<AtractivoTuristico>> call(String id) =>
      _repositorio.obtenerPorId(id);
}
