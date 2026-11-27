import 'package:smart_tourism_ar/core/domain/value_objects/pagina.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/visitas/domain/entities/visita.dart';

/// Contrato de visitas (docs/03, sección 6.5).
abstract class VisitaRepository {
  /// Atómico (una transacción SQLite): inserta la visita y encola la
  /// operación solo si no existe otra visita del mismo atractivo con
  /// `fechaUtc >= ventanaDesdeUtc`. Devuelve `false` si ya había una.
  /// Idempotente por id.
  Future<Resultado<bool>> registrar(
    Visita visita, {
    required DateTime ventanaDesdeUtc,
  });

  Future<Resultado<Visita?>> obtenerUltima({
    required String usuarioId,
    required String atractivoId,
  });

  Future<Resultado<Pagina<Visita>>> listar({
    required String usuarioId,
    String? cursor,
    int limite = 20,
  });

  Future<Resultado<void>> eliminar({
    required String usuarioId,
    required String visitaId,
  });
}
