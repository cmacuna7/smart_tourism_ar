import 'package:smart_tourism_ar/core/domain/puertos/reloj.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/auth/domain/repositories/auth_repository.dart';
import 'package:smart_tourism_ar/features/favoritos/domain/entities/favorito.dart';
import 'package:smart_tourism_ar/features/favoritos/domain/repositories/favorito_repository.dart';

/// Marca o desmarca un favorito y devuelve el nuevo estado (RF-08).
/// `marcar` y `desmarcar` son idempotentes; la UI debe evitar pulsaciones
/// concurrentes sobre el mismo atractivo.
final class AlternarFavorito {
  const AlternarFavorito(this._auth, this._favoritos, this._reloj);

  final AuthRepository _auth;
  final FavoritoRepository _favoritos;
  final Reloj _reloj;

  Future<Resultado<bool>> call(String atractivoId) async {
    final usuario = _auth.usuarioActual;
    if (usuario == null) return const Fallo(NoAutorizadoFailure());
    final actual = await _favoritos.esFavorito(
      usuarioId: usuario.id,
      atractivoId: atractivoId,
    );
    return switch (actual) {
      Fallo(:final failure) => Fallo(failure),
      Exito(valor: final esFavorito) => _aplicar(
        usuario.id,
        atractivoId,
        marcar: !esFavorito,
      ),
    };
  }

  Future<Resultado<bool>> _aplicar(
    String usuarioId,
    String atractivoId, {
    required bool marcar,
  }) async {
    final fecha = _reloj.ahoraUtc();
    final resultado = marcar
        ? await _favoritos.marcar(
            Favorito(
              usuarioId: usuarioId,
              atractivoId: atractivoId,
              fechaUtc: fecha,
            ),
          )
        : await _favoritos.desmarcar(
            usuarioId: usuarioId,
            atractivoId: atractivoId,
            fechaUtc: fecha,
          );
    return resultado.when<Resultado<bool>>(
      exito: (_) => Exito(marcar),
      fallo: Fallo.new,
    );
  }
}
