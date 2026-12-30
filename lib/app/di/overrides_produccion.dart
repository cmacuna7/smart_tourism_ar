import 'dart:async';

import 'package:flutter_riverpod/misc.dart';
import 'package:smart_tourism_ar/app/di/proveedores_infraestructura.dart';
import 'package:smart_tourism_ar/app/di/puertos_dependencias.dart';
import 'package:smart_tourism_ar/core/data/plataforma/generador_ids_uuid.dart';
import 'package:smart_tourism_ar/core/data/plataforma/monitor_conectividad_plus.dart';
import 'package:smart_tourism_ar/core/data/plataforma/reloj_sistema.dart';
import 'package:smart_tourism_ar/features/atractivos/data/repositories/atractivo_repository_impl.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/adaptadores/narrador_voz_flutter_tts.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/viewmodels/atractivos_dependencias.dart';
import 'package:smart_tourism_ar/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/auth_dependencias.dart';
import 'package:smart_tourism_ar/features/favoritos/data/repositories/favorito_repository_impl.dart';
import 'package:smart_tourism_ar/features/favoritos/presentation/viewmodels/favoritos_dependencias.dart';
import 'package:smart_tourism_ar/features/reconocimiento/data/repositories/reconocimiento_repository_impl.dart';
import 'package:smart_tourism_ar/features/reconocimiento/presentation/viewmodels/reconocimiento_dependencias.dart';
import 'package:smart_tourism_ar/features/sincronizacion/data/repositories/sincronizacion_repository_impl.dart';
import 'package:smart_tourism_ar/features/sincronizacion/presentation/viewmodels/sincronizacion_dependencias.dart';
import 'package:smart_tourism_ar/features/visitas/data/repositories/visita_repository_impl.dart';
import 'package:smart_tourism_ar/features/visitas/presentation/viewmodels/visitas_dependencias.dart';

/// Sobrescribe cada provider de contrato con su implementación de `data`.
/// Es el único archivo que une `data` y `presentation` (plan 6.1). Las pruebas
/// reutilizan esta lista sobrescribiendo antes `baseDatosProvider`,
/// `firebaseAuthProvider` y `firestoreProvider`.
///
/// Una prueba de arranque comprueba que ningún provider de contrato queda sin
/// sobrescribir (no debe aparecer `UnimplementedError` en ejecución).
List<Override> crearOverridesProduccion() => [
  relojProvider.overrideWith((ref) => const RelojSistema()),
  generadorIdsProvider.overrideWith((ref) => GeneradorIdsUuid()),
  monitorConectividadProvider.overrideWith((ref) => MonitorConectividadPlus()),
  authRepositoryProvider.overrideWith(
    (ref) => AuthRepositoryImpl(
      ref.watch(authRemotoProvider),
      ref.watch(usuarioRemotoProvider),
      ref.watch(usuarioLocalProvider),
      ref.watch(monitorConectividadProvider),
      ref.watch(relojProvider),
    ),
  ),
  atractivoRepositoryProvider.overrideWith(
    (ref) => AtractivoRepositoryImpl(
      ref.watch(atractivoLocalProvider),
      ref.watch(metadatosSyncProvider),
      ref.watch(atractivoRemotoProvider),
      ref.watch(relojProvider),
    ),
  ),
  narradorVozProvider.overrideWith((ref) {
    final narrador = NarradorVozFlutterTts();
    ref.onDispose(() => unawaited(narrador.liberar()));
    return narrador;
  }),
  visitaRepositoryProvider.overrideWith(
    (ref) => VisitaRepositoryImpl(
      ref.watch(visitaLocalProvider),
      ref.watch(relojProvider),
    ),
  ),
  favoritoRepositoryProvider.overrideWith(
    (ref) => FavoritoRepositoryImpl(ref.watch(favoritoLocalProvider)),
  ),
  reconocimientoRepositoryProvider.overrideWith(
    (ref) =>
        ReconocimientoRepositoryImpl(ref.watch(reconocimientoLocalProvider)),
  ),
  sincronizacionRepositoryProvider.overrideWith(
    (ref) => SincronizacionRepositoryImpl(
      ref.watch(colaSincronizacionProvider),
      ref.watch(sincronizadorPendientesProvider),
      ref.watch(relojProvider),
    ),
  ),
];
