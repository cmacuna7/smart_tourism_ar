import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_tourism_ar/core/logging/registro.dart';
import 'package:smart_tourism_ar/features/auth/domain/entities/usuario.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/auth_dependencias.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/estado_sesion.dart';

/// Fuente única de la sesión para la UI y el router (cierra H16 del lado de
/// presentación).
///
/// `observarSesion()` NO es un stream compartido: cada llamada abre una
/// suscripción propia (hoy la usa también el disparador de sincronización).
/// Este notifier se suscribe UNA vez y reparte el estado a todos los
/// consumidores de la UI, que leen `sesionProvider` en vez del caso de uso.
///
/// Un suscriptor tardío recibe el usuario actual de dos maneras: el estado
/// inicial parte de `AuthRepository.usuarioActual` (si la sesión ya estaba
/// resuelta no queda en "cargando") y Firebase Auth emite el estado vigente al
/// suscribirse. Si la fuente fallase, se deniega por defecto (`SinSesion`).
final sesionProvider = NotifierProvider<SesionNotifier, EstadoSesion>(
  SesionNotifier.new,
);

class SesionNotifier extends Notifier<EstadoSesion> {
  @override
  EstadoSesion build() {
    final suscripcion = ref
        .read(observarSesionProvider)()
        .listen(_alRecibir, onError: _alFallar);
    ref.onDispose(() => unawaited(suscripcion.cancel()));
    final actual = ref.read(authRepositoryProvider).usuarioActual;
    return actual == null ? const SesionCargando() : SesionIniciada(actual);
  }

  void _alRecibir(Usuario? usuario) {
    state = usuario == null ? const SinSesion() : SesionIniciada(usuario);
  }

  void _alFallar(Object error) {
    Registro.error(
      'auth.sesion_con_error',
      campos: {'tipo': error.runtimeType.toString()},
    );
    state = const SinSesion();
  }
}

/// Tras un login o registro exitoso, si `sesionProvider` no lo refleja (por
/// ejemplo, su stream falló y quedó en `SinSesion`), se recrea: su estado
/// inicial parte de `AuthRepository.usuarioActual`, que el repositorio ya fijó
/// al abrir la sesión. Evita quedarse en el login con una sesión válida (B-4).
void asegurarSesionVigente(Ref ref) {
  if (ref.read(sesionProvider) is! SesionIniciada) {
    ref.invalidate(sesionProvider);
  }
}
