import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/auth_dependencias.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/ejecutar_seguro.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/estado_formulario_auth.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/mensajes_auth.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/sesion_dependencias.dart';

/// ViewModel del inicio de sesión. Tras un éxito no navega: el cambio de
/// `sesionProvider` hace que el router redirija al inicio (RF-01-E04).
final inicioSesionViewModelProvider =
    NotifierProvider.autoDispose<InicioSesionViewModel, EstadoFormularioAuth>(
      InicioSesionViewModel.new,
    );

class InicioSesionViewModel extends Notifier<EstadoFormularioAuth> {
  @override
  EstadoFormularioAuth build() => const EstadoFormularioAuth();

  /// Un segundo envío mientras hay uno en curso se ignora (doble toque).
  Future<void> enviar({
    required String correo,
    required String contrasena,
  }) async {
    if (state.enviando) return;
    state = const EstadoFormularioAuth(enviando: true);
    final resultado = await ejecutarSeguro(
      () => ref.read(iniciarSesionProvider)(
        correo: correo,
        contrasena: contrasena,
      ),
      'auth.inicio_sesion_excepcion',
    );
    if (!ref.mounted) return;
    state = resultado.when(
      exito: (_) => const EstadoFormularioAuth(),
      fallo: (f) => EstadoFormularioAuth(
        mensajeError: mensajeDeFallo(f, AccionAuth.iniciarSesion),
      ),
    );
    if (resultado is Exito) asegurarSesionVigente(ref);
  }
}
