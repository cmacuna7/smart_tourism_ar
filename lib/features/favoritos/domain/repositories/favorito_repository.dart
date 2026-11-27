import 'package:smart_tourism_ar/core/domain/value_objects/pagina.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/favoritos/domain/entities/favorito.dart';

/// Contrato de favoritos (docs/03, sección 6.6).
abstract class FavoritoRepository {
  /// Idempotente.
  Future<Resultado<void>> marcar(Favorito favorito);

  Future<Resultado<void>> desmarcar({
    required String usuarioId,
    required String atractivoId,
    required DateTime fechaUtc,
  });

  Future<Resultado<bool>> esFavorito({
    required String usuarioId,
    required String atractivoId,
  });

  Future<Resultado<Pagina<Favorito>>> listar({
    required String usuarioId,
    String? cursor,
    int limite = 50,
  });
}
