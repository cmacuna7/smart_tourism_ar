import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/features/auth/presentation/organisms/contenido_perfil.dart';
import 'package:smart_tourism_ar/features/auth/presentation/organisms/dialogo_confirmar_cierre.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/cierre_sesion_viewmodel.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/estado_sesion.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/sesion_dependencias.dart';

/// Página de perfil con el cierre de sesión (RF-01-E09). Si quedan
/// operaciones sin sincronizar, o no se pudo comprobarlo, pide confirmación
/// antes de descartarlas.
class PerfilPage extends ConsumerWidget {
  const PerfilPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(cierreSesionViewModelProvider, (anterior, actual) {
      final pidePendientes =
          actual.pendientes != null &&
          actual.pendientes != anterior?.pendientes;
      final pideSinComprobar =
          actual.noSePudoComprobar && !(anterior?.noSePudoComprobar ?? false);
      if (pidePendientes) {
        unawaited(
          _confirmar(
            context,
            ref,
            DialogoConfirmarCierre(
              titulo: kTituloPendientesDialogo,
              mensaje: mensajePendientesDialogo(actual.pendientes!),
              textoConfirmar: kBotonDescartarYCerrar,
            ),
          ),
        );
      } else if (pideSinComprobar) {
        unawaited(
          _confirmar(
            context,
            ref,
            const DialogoConfirmarCierre(
              titulo: kTituloNoSeComprobo,
              mensaje: kMensajeNoSeComprobo,
              textoConfirmar: kBotonCerrarDeTodosModos,
            ),
          ),
        );
      }
    });
    final sesion = ref.watch(sesionProvider);
    if (sesion is! SesionIniciada) return const SizedBox.shrink();
    final cierre = ref.watch(cierreSesionViewModelProvider);
    return ContenidoPerfil(
      nombre: sesion.usuario.nombre,
      correo: sesion.usuario.correo,
      cerrando: cierre.cerrando,
      mensajeError: cierre.mensajeError,
      alCerrarSesion: () =>
          unawaited(ref.read(cierreSesionViewModelProvider.notifier).cerrar()),
    );
  }

  Future<void> _confirmar(
    BuildContext context,
    WidgetRef ref,
    DialogoConfirmarCierre dialogo,
  ) async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (_) => dialogo,
    );
    if (!context.mounted) return;
    final viewModel = ref.read(cierreSesionViewModelProvider.notifier);
    if (confirmado ?? false) {
      await viewModel.cerrar(descartarPendientes: true);
    } else {
      viewModel.cancelarCierre();
    }
  }
}
