import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_tourism_ar/app/di/proveedores_infraestructura.dart';
import 'package:smart_tourism_ar/app/di/puertos_dependencias.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/viewmodels/atractivos_dependencias.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/auth_dependencias.dart';
import 'package:smart_tourism_ar/features/sincronizacion/domain/services/disparador_sincronizacion.dart';
import 'package:smart_tourism_ar/features/sincronizacion/presentation/viewmodels/sincronizacion_dependencias.dart';

/// Disparador de sincronización (arranque con sesión, inicio de sesión,
/// reconexión). Un único objeto por contenedor: se detiene al liberarlo.
/// Quien lo use debe llamar a `iniciar()` una vez (lo hace el arranque).
final disparadorSincronizacionProvider = Provider<DisparadorSincronizacion>((
  ref,
) {
  final enviarPendientes = ref.watch(sincronizarPendientesProvider);
  final refrescarCatalogo = ref.watch(refrescarCatalogoProvider);
  final proximoVencimiento = ref.watch(obtenerProximoVencimientoProvider);
  final disparador = DisparadorSincronizacion(
    sesion: ref.watch(observarSesionProvider)(),
    conectividad: ref.watch(monitorConectividadProvider),
    sincronizar: ({required conCatalogo}) async {
      final resumen = await enviarPendientes();
      final refrescado =
          conCatalogo &&
          (await refrescarCatalogo()).when(
            exito: (_) => true,
            fallo: (_) => false,
          );
      return (
        enviadas: resumen.when(exito: (r) => r.enviadas, fallo: (_) => 0),
        catalogoRefrescado: refrescado,
      );
    },
    escrituras: ref.watch(colaSincronizacionProvider).escrituras,
    // Un fallo al leer la cola se propaga: el disparador reintenta al suelo
    // del backoff en vez de dejar la cola parada.
    proximoVencimiento: () async => (await proximoVencimiento()).when(
      exito: (fecha) => fecha,
      fallo: (f) =>
          throw StateError('No se pudo leer la cola: ${f.runtimeType}'),
    ),
    reloj: ref.watch(relojProvider),
    alRecuperarRed: () async {
      await ref.read(adelantarReintentosDeRedProvider)();
    },
  );
  ref.onDispose(disparador.detener);
  return disparador;
});
