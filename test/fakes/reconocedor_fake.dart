import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/puertos/reconocedor_imagenes.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/value_objects/fotograma_imagen.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/value_objects/prediccion_imagen.dart';

/// Devuelve una secuencia fija de predicciones; falla cuando se agota.
final class ReconocedorFake implements ReconocedorImagenes {
  ReconocedorFake(this._predicciones, {this.versionModelo = '1.0.0'});

  final List<PrediccionImagen> _predicciones;
  int _indice = 0;
  bool liberado = false;

  @override
  final String versionModelo;

  @override
  Future<Resultado<void>> inicializar() async => const Exito(null);

  @override
  Future<Resultado<PrediccionImagen>> clasificar(
    FotogramaImagen fotograma,
  ) async {
    if (_indice >= _predicciones.length) {
      return const Fallo(ModeloNoDisponibleFailure());
    }
    return Exito(_predicciones[_indice++]);
  }

  @override
  Future<void> liberar() async => liberado = true;
}
