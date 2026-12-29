import 'package:smart_tourism_ar/core/data/cola/entrada_cola_model.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';

/// Envía una operación de la cola al servidor (Firestore; implementación real:
/// `DespachadorFirestore`).
///
/// La implementación debe ser idempotente (id fijo y payload determinista),
/// resolver los conflictos de favoritos según la regla de la última escritura
/// (plan 5.2) y traducir las excepciones del SDK a `Failure`, con timeout
/// explícito. Se invoca sin ninguna transacción SQLite abierta.
///
/// **No debe llamar a `SincronizacionRepository.esperarFin()` ni esperar al
/// propio sincronizador** (hallazgo N9): `esperarFin()` completa cuando termina
/// la pasada en curso, y esa pasada está esperando justamente a este envío, de
/// modo que habría un interbloqueo. Tampoco debe llamar a
/// `sincronizarPendientes` y esperar su resultado: una llamada concurrente solo
/// marca "repetir" y devuelve 0.
abstract class DespachadorRemoto {
  Future<Resultado<void>> enviar(EntradaColaModel entrada);
}
