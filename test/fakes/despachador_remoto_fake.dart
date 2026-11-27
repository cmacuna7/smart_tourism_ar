import 'package:smart_tourism_ar/core/data/cola/entrada_cola_model.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/sincronizacion/data/datasources/remote/despachador_remoto.dart';

/// Despachador remoto controlable: registra lo enviado y responde según
/// [respuesta]. [alEnviar] permite simular trabajo concurrente durante el envío.
final class DespachadorRemotoFake implements DespachadorRemoto {
  final List<String> enviados = [];

  Resultado<void> Function(EntradaColaModel) respuesta = (_) =>
      const Exito(null);

  Future<void> Function(EntradaColaModel)? alEnviar;

  @override
  Future<Resultado<void>> enviar(EntradaColaModel entrada) async {
    enviados.add(entrada.entidadId);
    await alEnviar?.call(entrada);
    return respuesta(entrada);
  }
}
