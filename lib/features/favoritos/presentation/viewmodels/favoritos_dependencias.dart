import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_tourism_ar/app/di/puertos_dependencias.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/auth_dependencias.dart';
import 'package:smart_tourism_ar/features/favoritos/domain/repositories/favorito_repository.dart';
import 'package:smart_tourism_ar/features/favoritos/domain/usecases/alternar_favorito.dart';
import 'package:smart_tourism_ar/features/favoritos/domain/usecases/listar_favoritos.dart';

/// API de DI de la feature `favoritos`.
final favoritoRepositoryProvider = Provider<FavoritoRepository>(
  (ref) => throw UnimplementedError('Se sobrescribe en app/di'),
);

final alternarFavoritoProvider = Provider<AlternarFavorito>(
  (ref) => AlternarFavorito(
    ref.watch(authRepositoryProvider),
    ref.watch(favoritoRepositoryProvider),
    ref.watch(relojProvider),
  ),
);

final listarFavoritosProvider = Provider<ListarFavoritos>(
  (ref) => ListarFavoritos(
    ref.watch(authRepositoryProvider),
    ref.watch(favoritoRepositoryProvider),
  ),
);
