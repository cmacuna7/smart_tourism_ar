import 'package:smart_tourism_ar/core/data/cola/entrada_cola_model.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';

/// Envía a Firestore las operaciones de cola de un tipo de entidad. Cada
/// feature implementa el suyo; `DespachadorFirestore` elige según la entidad.
/// Mismas reglas que `DespachadorRemoto`: idempotente, sin transacciones
/// SQLite abiertas y sin llamar a `esperarFin()`.
abstract class EscritorRemotoEntidad {
  Future<Resultado<void>> enviar(EntradaColaModel entrada);
}
