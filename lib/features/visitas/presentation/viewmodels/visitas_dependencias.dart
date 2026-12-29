import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_tourism_ar/app/di/puertos_dependencias.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/auth_dependencias.dart';
import 'package:smart_tourism_ar/features/visitas/domain/repositories/visita_repository.dart';
import 'package:smart_tourism_ar/features/visitas/domain/usecases/listar_visitas.dart';
import 'package:smart_tourism_ar/features/visitas/domain/usecases/registrar_visita.dart';

/// API de DI de la feature `visitas`.
final visitaRepositoryProvider = Provider<VisitaRepository>(
  (ref) => throw UnimplementedError('Se sobrescribe en app/di'),
);

final registrarVisitaProvider = Provider<RegistrarVisita>(
  (ref) => RegistrarVisita(
    ref.watch(authRepositoryProvider),
    ref.watch(visitaRepositoryProvider),
    ref.watch(relojProvider),
    ref.watch(generadorIdsProvider),
  ),
);

final listarVisitasProvider = Provider<ListarVisitas>(
  (ref) => ListarVisitas(
    ref.watch(authRepositoryProvider),
    ref.watch(visitaRepositoryProvider),
  ),
);
