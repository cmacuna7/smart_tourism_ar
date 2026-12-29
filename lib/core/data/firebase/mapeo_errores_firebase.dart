import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';

/// Traduce una excepción de Firestore u otro servicio de Firebase a `Failure`
/// sin exponer detalles internos (plan 6.2). Clasificación de reintentos de la
/// cola (`PoliticaReintentos.esRecuperable`: solo `NoAutorizado`,
/// `Validacion` y `DatosInvalidos` no lo son):
/// - no recuperables (pasan a `fallida`): `permission-denied` (se reactivan una
///   vez por arranque, por si el dato dejó de ser rechazado), `invalid-argument`
///   y `out-of-range`;
/// - recuperables, con hasta 8 intentos: `unauthenticated`, `failed-precondition`,
///   `aborted`, `cancelled`, `internal`, `unknown`, y también `not-found` y
///   `already-exists` (el estado remoto puede cambiar entre intentos);
/// - sin gastar intentos (se reprograma y se detiene la pasada): `unavailable`,
///   `deadline-exceeded` (con un tope aparte de timeouts) y `resource-exhausted`
///   (cuota; espera larga).
Failure mapearErrorFirebase(Object error) {
  if (error is FirebaseAuthException) return mapearErrorAuth(error);
  if (error is TimeoutException) return const TiempoAgotadoFailure();
  if (error is FirebaseException) return _mapearCodigo(error.code);
  if (_esDatoMalformado(error)) return const DatosInvalidosFailure();
  return const DesconocidoFailure();
}

bool _esDatoMalformado(Object error) =>
    error is FormatException ||
    error is ArgumentError ||
    error is TypeError ||
    error is AssertionError;

Failure _mapearCodigo(String codigo) => switch (codigo) {
  'permission-denied' => const NoAutorizadoFailure(),
  'invalid-argument' || 'out-of-range' => const DatosInvalidosFailure(),
  'unauthenticated' ||
  'failed-precondition' => const ServicioNoDisponibleFailure(),
  'not-found' => const NoEncontradoFailure(),
  'already-exists' => const ConflictoFailure(),
  'unavailable' => const SinConexionFailure(),
  'deadline-exceeded' => const TiempoAgotadoFailure(),
  'resource-exhausted' => const LimiteDeUsoFailure(),
  _ => const ServicioNoDisponibleFailure(),
};

/// Códigos de `FirebaseAuthException` a `Failure` (docs/03, sección 5.4).
/// `invalid-credential`, `user-not-found`, `wrong-password` y `user-disabled`
/// comparten el mismo resultado (mensaje único) para no revelar el estado de
/// la cuenta.
Failure mapearErrorAuth(FirebaseAuthException error) => switch (error.code) {
  'email-already-in-use' => const UsuarioYaExisteFailure(),
  'invalid-email' => const ValidacionFailure({'correo': 'Correo no válido'}),
  'weak-password' || 'password-does-not-meet-requirements' =>
    const ValidacionFailure({'contrasena': 'La contraseña es demasiado débil'}),
  'invalid-credential' ||
  'user-not-found' ||
  'wrong-password' => const CredencialesInvalidasFailure(),
  'too-many-requests' => const DemasiadosIntentosFailure(),
  'network-request-failed' => const SinConexionFailure(),
  'user-disabled' => const CredencialesInvalidasFailure(),
  'operation-not-allowed' => const ServicioNoDisponibleFailure(),
  _ => const DesconocidoFailure(),
};
