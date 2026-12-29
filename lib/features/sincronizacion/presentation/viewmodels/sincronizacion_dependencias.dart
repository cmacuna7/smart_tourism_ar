import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/auth_dependencias.dart';
import 'package:smart_tourism_ar/features/sincronizacion/domain/repositories/sincronizacion_repository.dart';
import 'package:smart_tourism_ar/features/sincronizacion/domain/usecases/adelantar_reintentos_de_red.dart';
import 'package:smart_tourism_ar/features/sincronizacion/domain/usecases/observar_pendientes.dart';
import 'package:smart_tourism_ar/features/sincronizacion/domain/usecases/obtener_proximo_vencimiento.dart';
import 'package:smart_tourism_ar/features/sincronizacion/domain/usecases/reintentar_fallidas.dart';
import 'package:smart_tourism_ar/features/sincronizacion/domain/usecases/sincronizar_pendientes.dart';

/// API de DI de la feature `sincronizacion`.
final sincronizacionRepositoryProvider = Provider<SincronizacionRepository>(
  (ref) => throw UnimplementedError('Se sobrescribe en app/di'),
);

final sincronizarPendientesProvider = Provider<SincronizarPendientes>(
  (ref) => SincronizarPendientes(
    ref.watch(authRepositoryProvider),
    ref.watch(sincronizacionRepositoryProvider),
  ),
);

final observarPendientesProvider = Provider<ObservarPendientes>(
  (ref) => ObservarPendientes(
    ref.watch(authRepositoryProvider),
    ref.watch(sincronizacionRepositoryProvider),
  ),
);

final reintentarFallidasProvider = Provider<ReintentarFallidas>(
  (ref) => ReintentarFallidas(
    ref.watch(authRepositoryProvider),
    ref.watch(sincronizacionRepositoryProvider),
  ),
);

final obtenerProximoVencimientoProvider = Provider<ObtenerProximoVencimiento>(
  (ref) => ObtenerProximoVencimiento(
    ref.watch(authRepositoryProvider),
    ref.watch(sincronizacionRepositoryProvider),
  ),
);

final adelantarReintentosDeRedProvider = Provider<AdelantarReintentosDeRed>(
  (ref) => AdelantarReintentosDeRed(
    ref.watch(authRepositoryProvider),
    ref.watch(sincronizacionRepositoryProvider),
  ),
);
