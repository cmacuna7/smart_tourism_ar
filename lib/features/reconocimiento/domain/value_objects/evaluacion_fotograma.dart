import 'package:smart_tourism_ar/features/reconocimiento/domain/value_objects/resultado_reconocimiento.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/value_objects/ventana_estabilidad.dart';

/// Resultado de evaluar un fotograma y la ventana que sigue al ViewModel.
final class EvaluacionFotograma {
  const EvaluacionFotograma({required this.resultado, required this.ventana});

  final ResultadoReconocimiento resultado;
  final VentanaEstabilidad ventana;
}
