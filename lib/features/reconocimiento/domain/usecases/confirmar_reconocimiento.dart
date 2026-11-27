import 'package:smart_tourism_ar/core/domain/puertos/generador_ids.dart';
import 'package:smart_tourism_ar/core/domain/puertos/reloj.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/repositories/atractivo_repository.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/entities/reconocimiento.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/repositories/reconocimiento_repository.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/value_objects/confirmacion_reconocimiento.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/value_objects/resultado_reconocimiento.dart';

/// Resuelve el atractivo de una predicción estable y registra el
/// `Reconocimiento` con la versión del modelo (RF-03).
final class ConfirmarReconocimiento {
  const ConfirmarReconocimiento(
    this._atractivos,
    this._reconocimientos,
    this._reloj,
    this._ids,
  );

  final AtractivoRepository _atractivos;
  final ReconocimientoRepository _reconocimientos;
  final Reloj _reloj;
  final GeneradorIds _ids;

  Future<Resultado<Reconocido>> call(ConfirmacionReconocimiento datos) async {
    final prediccion = datos.prediccion;
    final atractivo = await _atractivos.obtenerPorEtiqueta(prediccion.etiqueta);
    switch (atractivo) {
      case Fallo(:final failure):
        return Fallo(failure);
      case Exito(:final valor):
        final reconocimiento = Reconocimiento(
          id: _ids.nuevo(),
          usuarioId: datos.usuarioId,
          atractivoId: valor.id,
          etiqueta: prediccion.etiqueta,
          confianza: prediccion.confianza,
          umbralAplicado: datos.umbralAplicado,
          versionModelo: datos.versionModelo,
          fechaUtc: _reloj.ahoraUtc(),
        );
        final registro = await _reconocimientos.registrar(reconocimiento);
        return registro.when<Resultado<Reconocido>>(
          exito: (_) => Exito(
            Reconocido(reconocimiento: reconocimiento, atractivo: valor),
          ),
          fallo: Fallo.new,
        );
    }
  }
}
