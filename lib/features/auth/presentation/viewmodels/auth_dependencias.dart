import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_tourism_ar/app/di/puertos_dependencias.dart';
import 'package:smart_tourism_ar/features/auth/domain/repositories/auth_repository.dart';
import 'package:smart_tourism_ar/features/auth/domain/usecases/cerrar_sesion.dart';
import 'package:smart_tourism_ar/features/auth/domain/usecases/iniciar_sesion.dart';
import 'package:smart_tourism_ar/features/auth/domain/usecases/observar_sesion.dart';
import 'package:smart_tourism_ar/features/auth/domain/usecases/registrar_turista.dart';
import 'package:smart_tourism_ar/features/sincronizacion/presentation/viewmodels/sincronizacion_dependencias.dart';

/// API de DI de la feature `auth`: contrato sin implementación (se sobrescribe
/// en `app/di`) y UseCases compuestos a partir de él.
final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => throw UnimplementedError('Se sobrescribe en app/di'),
);

final registrarTuristaProvider = Provider<RegistrarTurista>(
  (ref) => RegistrarTurista(ref.watch(authRepositoryProvider)),
);

final iniciarSesionProvider = Provider<IniciarSesion>(
  (ref) => IniciarSesion(ref.watch(authRepositoryProvider)),
);

final observarSesionProvider = Provider<ObservarSesion>(
  (ref) => ObservarSesion(ref.watch(authRepositoryProvider)),
);

final cerrarSesionProvider = Provider<CerrarSesion>(
  (ref) => CerrarSesion(
    ref.watch(authRepositoryProvider),
    ref.watch(sincronizacionRepositoryProvider),
    ref.watch(monitorConectividadProvider),
  ),
);
