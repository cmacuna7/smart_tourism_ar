import 'package:smart_tourism_ar/features/reconocimiento/domain/value_objects/configuracion_reconocimiento.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/value_objects/prediccion_imagen.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/value_objects/resultado_reconocimiento.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/value_objects/ventana_estabilidad.dart';

/// Decisión sobre una predicción: ventana siguiente y, si aplica, el motivo
/// de descarte o la confirmación.
final class DecisionPrediccion {
  const DecisionPrediccion({
    required this.ventana,
    this.motivoNoReconocido,
    this.confirmada = false,
  });

  final VentanaEstabilidad ventana;
  final MotivoNoReconocido? motivoNoReconocido;

  /// `true` tras `fotogramasEstables` fotogramas consecutivos iguales.
  final bool confirmada;
}

/// Regla pura de decisión de docs/03, sección 5.3: clase ninguno, umbral,
/// margen y estabilidad de fotogramas consecutivos.
final class PoliticaReconocimiento {
  const PoliticaReconocimiento([
    this.configuracion = const ConfiguracionReconocimiento(),
  ]);

  final ConfiguracionReconocimiento configuracion;

  DecisionPrediccion evaluar(
    PrediccionImagen prediccion,
    VentanaEstabilidad ventana,
  ) {
    final motivo = _motivoDescarte(prediccion);
    if (motivo != null) {
      return DecisionPrediccion(
        ventana: const VentanaEstabilidad(),
        motivoNoReconocido: motivo,
      );
    }
    final consecutivos = prediccion.etiqueta == ventana.etiqueta
        ? ventana.consecutivos + 1
        : 1;
    return DecisionPrediccion(
      ventana: VentanaEstabilidad(
        etiqueta: prediccion.etiqueta,
        consecutivos: consecutivos,
      ),
      confirmada: consecutivos >= configuracion.fotogramasEstables,
    );
  }

  MotivoNoReconocido? _motivoDescarte(PrediccionImagen prediccion) {
    if (prediccion.etiqueta == configuracion.etiquetaNinguno) {
      return MotivoNoReconocido.claseNinguno;
    }
    if (prediccion.confianza < configuracion.umbralConfianza) {
      return MotivoNoReconocido.bajoUmbral;
    }
    final margen = prediccion.confianza - prediccion.confianzaSegunda;
    if (margen < configuracion.margenMinimo) {
      return MotivoNoReconocido.margenInsuficiente;
    }
    return null;
  }
}
