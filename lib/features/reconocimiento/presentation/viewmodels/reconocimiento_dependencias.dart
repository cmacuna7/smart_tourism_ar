import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/repositories/reconocimiento_repository.dart';

/// API de DI de la feature `reconocimiento`. Solo el repositorio de
/// persistencia: `ReconocedorImagenes` (TFLite) y sus UseCases llegan en la
/// Fase 4.
final reconocimientoRepositoryProvider = Provider<ReconocimientoRepository>(
  (ref) => throw UnimplementedError('Se sobrescribe en app/di'),
);
