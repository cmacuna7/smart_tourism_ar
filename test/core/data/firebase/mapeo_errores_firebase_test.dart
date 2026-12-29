// Plan 6.2 y docs/03 5.4: traducción de excepciones de Firebase a Failure sin
// exponer detalles internos, y política de reintentos asociada.
import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/data/firebase/ejecucion_firebase.dart';
import 'package:smart_tourism_ar/core/data/firebase/mapeo_errores_firebase.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/sincronizacion/data/politica_reintentos.dart';

FirebaseException _firestore(String codigo) => FirebaseException(
  plugin: 'cloud_firestore',
  code: codigo,
  message: 'detalle interno con ana@correo.ec',
);

void main() {
  group('Firestore', () {
    final casos = <String, Type>{
      'permission-denied': NoAutorizadoFailure,
      // H4: el token caducado se renueva solo, por eso es recuperable.
      'unauthenticated': ServicioNoDisponibleFailure,
      'invalid-argument': DatosInvalidosFailure,
      'failed-precondition': ServicioNoDisponibleFailure,
      'not-found': NoEncontradoFailure,
      'unavailable': SinConexionFailure,
      'deadline-exceeded': TiempoAgotadoFailure,
      'resource-exhausted': LimiteDeUsoFailure,
      'aborted': ServicioNoDisponibleFailure,
      'internal': ServicioNoDisponibleFailure,
    };

    for (final entrada in casos.entries) {
      test('${entrada.key} se traduce a ${entrada.value}', () {
        expect(
          mapearErrorFirebase(_firestore(entrada.key)).runtimeType,
          entrada.value,
        );
      });
    }

    test(
      'la política de reintentos distingue recuperables de no recuperables',
      () {
        final politica = PoliticaReintentos();
        for (final codigo in ['permission-denied', 'invalid-argument']) {
          expect(
            politica.esRecuperable(mapearErrorFirebase(_firestore(codigo))),
            isFalse,
            reason: codigo,
          );
        }
        for (final codigo in [
          'unavailable',
          'deadline-exceeded',
          'resource-exhausted',
          'aborted',
          'unauthenticated',
          'failed-precondition',
        ]) {
          expect(
            politica.esRecuperable(mapearErrorFirebase(_firestore(codigo))),
            isTrue,
            reason: codigo,
          );
        }
      },
    );

    test('el mensaje del Failure no contiene el detalle de la excepción', () {
      final failure = mapearErrorFirebase(_firestore('permission-denied'));

      expect(failure.mensaje, isNot(contains('ana@correo.ec')));
    });
  });

  group('otras excepciones', () {
    test('TimeoutException es TiempoAgotado', () {
      expect(
        mapearErrorFirebase(TimeoutException('x')),
        isA<TiempoAgotadoFailure>(),
      );
    });

    test('datos malformados son DatosInvalidos', () {
      expect(
        mapearErrorFirebase(const FormatException('x')),
        isA<DatosInvalidosFailure>(),
      );
      expect(
        mapearErrorFirebase(ArgumentError('x')),
        isA<DatosInvalidosFailure>(),
      );
    });

    test('una excepción desconocida es DesconocidoFailure', () {
      expect(mapearErrorFirebase(StateError('x')), isA<DesconocidoFailure>());
    });
  });

  group('Auth', () {
    Failure mapear(String codigo) =>
        mapearErrorAuth(FirebaseAuthException(code: codigo));

    test('invalid-credential, user-not-found, wrong-password y user-disabled: '
        'mensaje único', () {
      final mensajes = {
        for (final c in [
          'invalid-credential',
          'user-not-found',
          'wrong-password',
          'user-disabled',
        ])
          mapear(c).mensaje,
      };

      expect(mensajes, {const CredencialesInvalidasFailure().mensaje});
    });

    for (final codigo in [
      'weak-password',
      'password-does-not-meet-requirements',
    ]) {
      test('B-5: $codigo es una validación de contraseña insuficiente', () {
        final f = mapear(codigo);

        expect(f, isA<ValidacionFailure>());
        expect((f as ValidacionFailure).errores.keys, ['contrasena']);
      });
    }

    test('resto de códigos de docs/03 5.4', () {
      expect(mapear('email-already-in-use'), isA<UsuarioYaExisteFailure>());
      expect(mapear('invalid-email'), isA<ValidacionFailure>());
      expect(mapear('weak-password'), isA<ValidacionFailure>());
      expect(mapear('too-many-requests'), isA<DemasiadosIntentosFailure>());
      expect(mapear('network-request-failed'), isA<SinConexionFailure>());
      expect(mapear('user-disabled'), isA<CredencialesInvalidasFailure>());
      expect(
        mapear('operation-not-allowed'),
        isA<ServicioNoDisponibleFailure>(),
      );
      expect(mapear('algo-nuevo'), isA<DesconocidoFailure>());
    });

    test('mapearErrorFirebase delega los errores de Auth', () {
      expect(
        mapearErrorFirebase(FirebaseAuthException(code: 'wrong-password')),
        isA<CredencialesInvalidasFailure>(),
      );
    });
  });

  group('ejecutarFirebase', () {
    test('devuelve Exito con el valor', () async {
      final r = await ejecutarFirebase(() async => 42);

      expect((r as Exito<int>).valor, 42);
    });

    test('traduce una excepción a Fallo', () async {
      final r = await ejecutarFirebase<int>(
        () async => throw _firestore('unavailable'),
      );

      expect((r as Fallo<int>).failure, isA<SinConexionFailure>());
    });

    test('un timeout explícito es TiempoAgotado', () async {
      final r = await ejecutarFirebase<int>(
        () => Completer<int>().future,
        timeout: const Duration(milliseconds: 20),
      );

      expect((r as Fallo<int>).failure, isA<TiempoAgotadoFailure>());
    });
  });
}
