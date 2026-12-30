import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/repositories/atractivo_repository.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/usecases/listar_atractivos_cercanos.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/usecases/obtener_atractivo.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/usecases/obtener_catalogo.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/usecases/refrescar_catalogo.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/adaptadores/narrador_voz.dart';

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

/// Motor de narración por voz (adaptador de presentación). Sin implementación
/// aquí: `app/di` lo sobrescribe con `NarradorVozFlutterTts` y las pruebas con
/// un fake. Es `autoDispose`: vive mientras algún `NarracionViewModel` lo use.
///
/// Restricción: hay UN solo motor y por tanto UNA narración activa. Todas las
/// `NarracionViewModel(id)` comparten el mismo stream de estado y, al
/// desecharse una, se detiene la voz aunque la hubiera iniciado otra. Es
/// aceptable porque solo hay una ficha (o ficha + `ArPage` del mismo id) a la
/// vez; si algún día hubiera fichas simultáneas, habría que crear un narrador
/// por id.
final narradorVozProvider = Provider.autoDispose<NarradorVoz>(
  (ref) => throw UnimplementedError('Se sobrescribe en app/di'),
);
