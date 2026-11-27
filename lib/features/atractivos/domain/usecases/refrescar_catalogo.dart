import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/repositories/atractivo_repository.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/value_objects/resumen_refresco.dart';

/// Refresca de forma incremental la caché del catálogo (RF-02).
final class RefrescarCatalogo {
  const RefrescarCatalogo(this._repositorio);

  final AtractivoRepository _repositorio;

  Future<Resultado<ResumenRefresco>> call() => _repositorio.refrescarCatalogo();
}
