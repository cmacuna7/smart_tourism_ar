import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/auth/domain/repositories/auth_repository.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/puertos/reconocedor_imagenes.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/services/politica_reconocimiento.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/usecases/confirmar_reconocimiento.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/value_objects/confirmacion_reconocimiento.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/value_objects/evaluacion_fotograma.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/value_objects/fotograma_imagen.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/value_objects/prediccion_imagen.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/value_objects/resultado_reconocimiento.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/value_objects/ventana_estabilidad.dart';

/// Clasifica un fotograma y aplica clase ninguno, umbral, margen y
/// estabilidad; al confirmar, registra el reconocimiento (RF-03).
final class ReconocerAtractivo {
  const ReconocerAtractivo(
    this._reconocedor,
    this._confirmar,
    this._auth, [
    this._politica = const PoliticaReconocimiento(),
  ]);

  final ReconocedorImagenes _reconocedor;
  final ConfirmarReconocimiento _confirmar;
  final AuthRepository _auth;
  final PoliticaReconocimiento _politica;

  Future<Resultado<EvaluacionFotograma>> call({
    required FotogramaImagen fotograma,
    required VentanaEstabilidad ventana,
  }) async {
    final usuario = _auth.usuarioActual;
    if (usuario == null) return const Fallo(NoAutorizadoFailure());
    final clasificacion = await _reconocedor.clasificar(fotograma);
    switch (clasificacion) {
      case Fallo(:final failure):
        return Fallo(failure);
      case Exito(:final valor):
        final decision = _politica.evaluar(valor, ventana);
        if (!decision.confirmada) return Exito(_parcial(decision, valor));
        return _confirmarYResponder(usuario.id, valor);
    }
  }

  EvaluacionFotograma _parcial(
    DecisionPrediccion decision,
    PrediccionImagen prediccion,
  ) {
    final motivo = decision.motivoNoReconocido;
    final ResultadoReconocimiento resultado = motivo != null
        ? NoReconocido(motivo)
        : CandidatoEnCurso(
            etiqueta: prediccion.etiqueta,
            consecutivos: decision.ventana.consecutivos,
          );
    return EvaluacionFotograma(resultado: resultado, ventana: decision.ventana);
  }

  Future<Resultado<EvaluacionFotograma>> _confirmarYResponder(
    String usuarioId,
    PrediccionImagen prediccion,
  ) async {
    final confirmacion = await _confirmar(
      ConfirmacionReconocimiento(
        usuarioId: usuarioId,
        prediccion: prediccion,
        versionModelo: _reconocedor.versionModelo,
        umbralAplicado: _politica.configuracion.umbralConfianza,
      ),
    );
    return confirmacion.when<Resultado<EvaluacionFotograma>>(
      exito: (reconocido) => Exito(
        EvaluacionFotograma(
          resultado: reconocido,
          ventana: const VentanaEstabilidad(),
        ),
      ),
      fallo: Fallo.new,
    );
  }
}
