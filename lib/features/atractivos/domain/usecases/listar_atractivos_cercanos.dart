import 'package:smart_tourism_ar/core/domain/value_objects/coordenada.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/core/utils/haversine.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/repositories/atractivo_repository.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/value_objects/atractivo_con_distancia.dart';

/// Radio de búsqueda por defecto, en metros.
const double kRadioCercanosMetros = 5000;

/// Atractivos activos dentro de un radio, ordenados por cercanía (RF-06).
final class ListarAtractivosCercanos {
  const ListarAtractivosCercanos(this._repositorio);

  final AtractivoRepository _repositorio;

  Future<Resultado<List<AtractivoConDistancia>>> call({
    required Coordenada origen,
    double radioMetros = kRadioCercanosMetros,
  }) async {
    if (!radioMetros.isFinite || radioMetros <= 0) {
      return const Fallo(ValidacionFailure({'radio': 'Debe ser positivo'}));
    }
    if (!origen.latitud.isFinite || !origen.longitud.isFinite) {
      return const Fallo(ValidacionFailure({'origen': 'Ubicación no válida'}));
    }
    final catalogo = await _repositorio.obtenerCatalogo();
    return catalogo.when<Resultado<List<AtractivoConDistancia>>>(
      exito: (lista) => Exito(_cercanos(lista, origen, radioMetros)),
      fallo: Fallo.new,
    );
  }

  List<AtractivoConDistancia> _cercanos(
    List<AtractivoTuristico> lista,
    Coordenada origen,
    double radioMetros,
  ) {
    final cercanos = [
      for (final atractivo in lista)
        AtractivoConDistancia(
          atractivo: atractivo,
          distanciaMetros: distanciaHaversineMetros(
            origen,
            atractivo.ubicacion,
          ),
        ),
    ].where((a) => a.distanciaMetros <= radioMetros).toList();
    return cercanos
      ..sort((a, b) => a.distanciaMetros.compareTo(b.distanciaMetros));
  }
}
