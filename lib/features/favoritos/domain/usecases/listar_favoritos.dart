import 'package:smart_tourism_ar/core/domain/value_objects/pagina.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/auth/domain/repositories/auth_repository.dart';
import 'package:smart_tourism_ar/features/favoritos/domain/entities/favorito.dart';
import 'package:smart_tourism_ar/features/favoritos/domain/repositories/favorito_repository.dart';

/// Lista paginada de favoritos del usuario actual (RF-08).
final class ListarFavoritos {
  const ListarFavoritos(this._auth, this._favoritos);

  final AuthRepository _auth;
  final FavoritoRepository _favoritos;

  Future<Resultado<Pagina<Favorito>>> call({String? cursor, int limite = 50}) {
    final usuario = _auth.usuarioActual;
    if (usuario == null) {
      return Future.value(const Fallo(NoAutorizadoFailure()));
    }
    return _favoritos.listar(
      usuarioId: usuario.id,
      cursor: cursor,
      limite: limite,
    );
  }
}
