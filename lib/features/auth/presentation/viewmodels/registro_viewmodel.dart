import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/auth_dependencias.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/ejecutar_seguro.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/estado_formulario_auth.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/mensajes_auth.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/sesion_dependencias.dart';

/// ViewModel del registro de turistas. Como en el inicio de sesión, la
/// navegación posterior la decide el router según la sesión (RF-01-E01).
final registroViewModelProvider =
    NotifierProvider.autoDispose<RegistroViewModel, EstadoFormularioAuth>(
      RegistroViewModel.new,
    );

class RegistroViewModel extends Notifier<EstadoFormularioAuth> {
  @override
  EstadoFormularioAuth build() => const EstadoFormularioAuth();

  /// Un segundo envío mientras hay uno en curso se ignora (doble toque).
  Future<void> enviar({
    required String nombre,
    required String correo,
    required String contrasena,
  }) async {
    if (state.enviando) return;
    state = const EstadoFormularioAuth(enviando: true);
    final resultado = await ejecutarSeguro(
      () => ref.read(registrarTuristaProvider)(
        nombre: nombre,
        correo: correo,
        contrasena: contrasena,
      ),
      'auth.registro_excepcion',
    );
    if (!ref.mounted) return;
    state = resultado.when(
      exito: (_) => const EstadoFormularioAuth(),
      fallo: (f) => EstadoFormularioAuth(
        mensajeError: mensajeDeFallo(f, AccionAuth.registrar),
      ),
    );
    if (resultado is Exito) asegurarSesionVigente(ref);
  }
}
