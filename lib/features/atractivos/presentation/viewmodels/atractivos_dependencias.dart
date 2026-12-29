import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/repositories/atractivo_repository.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/usecases/listar_atractivos_cercanos.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/usecases/obtener_atractivo.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/usecases/obtener_catalogo.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/usecases/refrescar_catalogo.dart';

/// API de DI de la feature `atractivos`.
final atractivoRepositoryProvider = Provider<AtractivoRepository>(
  (ref) => throw UnimplementedError('Se sobrescribe en app/di'),
);

final obtenerCatalogoProvider = Provider<ObtenerCatalogo>(
  (ref) => ObtenerCatalogo(ref.watch(atractivoRepositoryProvider)),
);

final refrescarCatalogoProvider = Provider<RefrescarCatalogo>(
  (ref) => RefrescarCatalogo(ref.watch(atractivoRepositoryProvider)),
);

final obtenerAtractivoProvider = Provider<ObtenerAtractivo>(
  (ref) => ObtenerAtractivo(ref.watch(atractivoRepositoryProvider)),
);

final listarAtractivosCercanosProvider = Provider<ListarAtractivosCercanos>(
  (ref) => ListarAtractivosCercanos(ref.watch(atractivoRepositoryProvider)),
);
