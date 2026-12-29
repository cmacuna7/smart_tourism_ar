import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:smart_tourism_ar/app/router/rutas.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/ui/templates/plantilla_hoja_formulario.dart';
import 'package:smart_tourism_ar/features/auth/presentation/molecules/cabecera_acceso.dart';
import 'package:smart_tourism_ar/features/auth/presentation/organisms/formulario_inicio_sesion.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/estado_sesion.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/inicio_sesion_viewmodel.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/sesion_dependencias.dart';

/// Página de inicio de sesión (RF-01). Conecta el formulario con su
/// ViewModel; la redirección tras entrar la hace el router según la sesión.
class InicioSesionPage extends ConsumerWidget {
  const InicioSesionPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Solo con sesión iniciada se ofrece al sistema guardar las credenciales;
    // el grupo de autofill se cancela al cerrar la pantalla (I-1).
    ref.listen(sesionProvider, (_, nueva) {
      if (nueva is SesionIniciada) TextInput.finishAutofillContext();
    });
    final estado = ref.watch(inicioSesionViewModelProvider);
    return PlantillaHojaFormulario(
      cabecera: const CabeceraAcceso(
        titulo: kTituloIniciarSesion,
        subtitulo: kSubtituloIniciarSesion,
      ),
      hoja: FormularioInicioSesion(
        enviando: estado.enviando,
        mensajeError: estado.mensajeError,
        alEnviar: (correo, contrasena) => unawaited(
          ref
              .read(inicioSesionViewModelProvider.notifier)
              .enviar(correo: correo, contrasena: contrasena),
        ),
        alIrARegistro: () => context.goNamed(Rutas.registroNombre),
      ),
    );
  }
}
