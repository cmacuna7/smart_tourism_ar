import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/auth/domain/value_objects/resultado_cierre_sesion.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/auth_dependencias.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/ejecutar_seguro.dart';

/// Estado del cierre de sesión. La UI debe pedir confirmación cuando
/// [pendientes] no es nulo (hay operaciones sin sincronizar) o cuando
/// [noSePudoComprobar] es `true` (falló el conteo de pendientes): en ambos
/// casos cerrar implica descartar lo que no se haya sincronizado (RF-01-E09,
/// P-05).
@immutable
final class EstadoCierreSesion {
  const EstadoCierreSesion({
    this.cerrando = false,
    this.pendientes,
    this.noSePudoComprobar = false,
    this.mensajeError,
  });

  final bool cerrando;
  final int? pendientes;
  final bool noSePudoComprobar;
  final String? mensajeError;

  @override
  bool operator ==(Object other) =>
      other is EstadoCierreSesion &&
      other.cerrando == cerrando &&
      other.pendientes == pendientes &&
      other.noSePudoComprobar == noSePudoComprobar &&
      other.mensajeError == mensajeError;

  @override
  int get hashCode =>
      Object.hash(cerrando, pendientes, noSePudoComprobar, mensajeError);
}

final cierreSesionViewModelProvider =
    NotifierProvider.autoDispose<CierreSesionViewModel, EstadoCierreSesion>(
      CierreSesionViewModel.new,
    );

class CierreSesionViewModel extends Notifier<EstadoCierreSesion> {
  @override
  EstadoCierreSesion build() => const EstadoCierreSesion();

  /// Si hay pendientes (o no se pudieron contar) y no se pide descartarlos,
  /// deja la petición en el estado sin cerrar. Con `descartarPendientes` el
  /// caso de uso omite el conteo. Al cerrar, el router lleva al login por la
  /// sesión.
  Future<void> cerrar({bool descartarPendientes = false}) async {
    if (state.cerrando) return;
    state = const EstadoCierreSesion(cerrando: true);
    final resultado = await ejecutarSeguro(
      () => ref.read(cerrarSesionProvider)(
        descartarPendientes: descartarPendientes,
      ),
      'auth.cierre_sesion_excepcion',
    );
    if (!ref.mounted) return;
    state = switch (resultado) {
      Exito(valor: HayPendientes(:final cantidad)) => EstadoCierreSesion(
        pendientes: cantidad,
      ),
      Exito() => const EstadoCierreSesion(),
      Fallo(failure: AlmacenamientoFailure()) => const EstadoCierreSesion(
        noSePudoComprobar: true,
      ),
      Fallo() => const EstadoCierreSesion(mensajeError: kErrorCerrarSesion),
    };
  }

  /// El usuario decide no cerrar sesión: se limpia la petición pendiente.
  void cancelarCierre() {
    if (state.cerrando) return;
    state = const EstadoCierreSesion();
  }
}
