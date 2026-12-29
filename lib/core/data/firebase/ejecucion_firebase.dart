import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:smart_tourism_ar/core/data/firebase/constantes_firebase.dart';
import 'package:smart_tourism_ar/core/data/firebase/mapeo_errores_firebase.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/core/logging/registro.dart';

/// Ejecuta una llamada remota con timeout explícito y traduce cualquier
/// excepción a `Failure`: ninguna cruza hacia `domain`. El log solo lleva el
/// tipo de la excepción, nunca su mensaje (podría incluir datos personales).
///
/// [alVencer] se invoca cuando vence el timeout: el `Future` original sigue
/// vivo (Dart no puede cancelarlo), así que quien lo necesite usa este aviso
/// para impedir efectos tardíos.
Future<Resultado<T>> ejecutarFirebase<T>(
  Future<T> Function() accion, {
  Duration timeout = kTimeoutFirebase,
  void Function()? alVencer,
}) async {
  try {
    return Exito(
      await accion().timeout(
        timeout,
        onTimeout: () {
          alVencer?.call();
          throw TimeoutException('Tiempo agotado', timeout);
        },
      ),
    );
  } on Object catch (error) {
    final failure = mapearErrorFirebase(error);
    Registro.aviso(
      'firebase.error',
      campos: {
        'tipo': error.runtimeType.toString(),
        'failure': failure.runtimeType.toString(),
      },
    );
    return Fallo(failure);
  }
}

/// Acción de una transacción; [comprobarVigente] lanza si el timeout ya venció.
typedef AccionTransaccion<T> = Future<T> Function(
  Transaction tx,
  void Function() comprobarVigente,
);

/// Transacción de Firestore con timeout efectivo (hallazgo H3). El `.timeout`
/// de Dart no cancela la transacción: si la lectura llega tarde, la acción
/// seguiría y escribiría fuera de plazo (y la baja se reintentaría después).
/// La acción debe llamar a `comprobarVigente()` tras cada lectura y antes de
/// escribir; si el timeout ya venció, lanza y no se escribe nada.
Future<Resultado<T>> ejecutarTransaccion<T>(
  FirebaseFirestore firestore,
  AccionTransaccion<T> accion, {
  int intentos = kIntentosTransaccion,
  Duration timeout = kTimeoutFirebase,
}) {
  var vencida = false;
  void comprobarVigente() {
    if (vencida) throw TimeoutException('Transacción vencida', timeout);
  }

  return ejecutarFirebase(
    () => firestore.runTransaction(
      (tx) => accion(tx, comprobarVigente),
      timeout: timeout,
      maxAttempts: intentos,
    ),
    timeout: timeout,
    alVencer: () => vencida = true,
  );
}
