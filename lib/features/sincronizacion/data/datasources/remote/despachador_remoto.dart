import 'package:smart_tourism_ar/core/data/cola/entrada_cola_model.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';

/// Envía una operación de la cola al servidor (Firestore, en una fase
/// posterior). Contrato mínimo para compilar y probar el sincronizador.
///
/// La implementación debe ser idempotente (id fijo y payload determinista),
/// resolver los conflictos de favoritos según la regla de la última escritura
/// (plan 5.2) y traducir las excepciones del SDK a `Failure`. Se invoca sin
/// ninguna transacción SQLite abierta.
abstract class DespachadorRemoto {
  Future<Resultado<void>> enviar(EntradaColaModel entrada);
}
