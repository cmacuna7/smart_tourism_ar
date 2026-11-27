import 'package:smart_tourism_ar/core/domain/value_objects/pagina.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/auth/domain/repositories/auth_repository.dart';
import 'package:smart_tourism_ar/features/visitas/domain/entities/visita.dart';
import 'package:smart_tourism_ar/features/visitas/domain/repositories/visita_repository.dart';

/// Historial paginado de visitas del usuario actual (RF-08).
final class ListarVisitas {
  const ListarVisitas(this._auth, this._visitas);

  final AuthRepository _auth;
  final VisitaRepository _visitas;

  Future<Resultado<Pagina<Visita>>> call({String? cursor, int limite = 20}) {
    final usuario = _auth.usuarioActual;
    if (usuario == null) {
      return Future.value(const Fallo(NoAutorizadoFailure()));
    }
    return _visitas.listar(
      usuarioId: usuario.id,
      cursor: cursor,
      limite: limite,
    );
  }
}
