import 'package:smart_tourism_ar/core/data/cola/entrada_cola_model.dart';
import 'package:smart_tourism_ar/core/data/firebase/escritor_remoto_entidad.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/tipo_entidad_sync.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/sincronizacion/data/datasources/remote/despachador_remoto.dart';

/// Despachador remoto real: delega cada operación en el escritor de su
/// entidad (visita, favorito o reconocimiento). Una entidad sin escritor es un
/// error de composición: se informa como `DatosInvalidosFailure` (no
/// recuperable) para no reintentar eternamente.
final class DespachadorFirestore implements DespachadorRemoto {
  const DespachadorFirestore(this._escritores);

  final Map<TipoEntidadSync, EscritorRemotoEntidad> _escritores;

  @override
  Future<Resultado<void>> enviar(EntradaColaModel entrada) {
    final escritor = _escritores[entrada.entidad];
    if (escritor == null) {
      return Future.value(const Fallo(DatosInvalidosFailure()));
    }
    return escritor.enviar(entrada);
  }
}
