// Cobertura de `Failure`: las pruebas con `const` no cuentan para lcov porque
// el constructor se evalúa en compilación. Aquí cada subtipo se construye en
// tiempo de ejecución mediante tear-offs (docs/03, sección 1).
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/tipo_permiso.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';

/// Un constructor sin argumentos por cada subtipo simple de `Failure`.
final List<Failure Function()> _constructoresSimples = [
  SinConexionFailure.new,
  TiempoAgotadoFailure.new,
  ServicioNoDisponibleFailure.new,
  LimiteDeUsoFailure.new,
  CredencialesInvalidasFailure.new,
  UsuarioYaExisteFailure.new,
  DemasiadosIntentosFailure.new,
  NoAutorizadoFailure.new,
  NoEncontradoFailure.new,
  ConflictoFailure.new,
  UbicacionNoDisponibleFailure.new,
  ModeloNoDisponibleFailure.new,
  RutaNoEncontradaFailure.new,
  DatosInvalidosFailure.new,
  AlmacenamientoFailure.new,
  DesconocidoFailure.new,
];

/// Texto técnico que nunca debe llegar al usuario (plan 6.2: errores sin
/// detalles internos).
final RegExp _detallesInternos = RegExp(
  r'exception|stacktrace|sqlite|sqflite|firebase|firestore|null|error code|'
  r'dio|socket|\.dart',
  caseSensitive: false,
);

void main() {
  group('Failure (cada subtipo, en tiempo de ejecución)', () {
    test('hay un constructor por cada subtipo del contrato', () {
      final tipos = {
        for (final construir in _constructoresSimples) construir().runtimeType,
        const ValidacionFailure({}).runtimeType,
        const PermisoDenegadoFailure(
          TipoPermiso.camara,
          permanente: false,
        ).runtimeType,
      };
      // 16 simples + Validacion + PermisoDenegado = 18 subtipos.
      expect(tipos, hasLength(18));
    });

    test('todos exponen un mensaje no vacío, en español y sin detalles', () {
      for (final construir in _constructoresSimples) {
        final failure = construir();
        expect(
          failure.mensaje.trim(),
          isNotEmpty,
          reason: '${failure.runtimeType}',
        );
        expect(
          failure.mensaje,
          isNot(matches(_detallesInternos)),
          reason: '${failure.runtimeType} filtra texto técnico',
        );
      }
    });

    test('los mensajes de subtipos distintos son distintos entre sí', () {
      final mensajes = _constructoresSimples.map((c) => c().mensaje).toList();
      expect(mensajes.toSet(), hasLength(mensajes.length));
    });

    test('cada instancia es un Failure y no hay estado compartido', () {
      for (final construir in _constructoresSimples) {
        final a = construir();
        final b = construir();
        expect(a, isA<Failure>());
        expect(identical(a, b), isFalse, reason: 'construcción en runtime');
        expect(a.mensaje, b.mensaje);
      }
    });

    test('ValidacionFailure conserva el mapa campo -> mensaje', () {
      final errores = <String, String>{'correo': 'Correo no válido'};
      final failure = ValidacionFailure(errores);
      expect(failure.errores, errores);
      expect(failure.mensaje, 'Datos inválidos');
      expect(const ValidacionFailure({}).errores, isEmpty);
    });

    test('PermisoDenegadoFailure expone permiso y permanencia', () {
      for (final permiso in TipoPermiso.values) {
        for (final permanente in [true, false]) {
          final failure = PermisoDenegadoFailure(
            permiso,
            permanente: permanente,
          );
          expect(failure.permiso, permiso);
          expect(failure.permanente, permanente);
          expect(failure.mensaje, 'Permiso denegado');
        }
      }
    });

    test('el switch sobre Failure es exhaustivo (sealed)', () {
      String clasificar(Failure f) => switch (f) {
        SinConexionFailure() ||
        TiempoAgotadoFailure() ||
        ServicioNoDisponibleFailure() ||
        LimiteDeUsoFailure() => 'red',
        CredencialesInvalidasFailure() ||
        UsuarioYaExisteFailure() ||
        DemasiadosIntentosFailure() ||
        NoAutorizadoFailure() => 'auth',
        ValidacionFailure() ||
        NoEncontradoFailure() ||
        ConflictoFailure() => 'negocio',
        PermisoDenegadoFailure() ||
        UbicacionNoDisponibleFailure() ||
        ModeloNoDisponibleFailure() => 'dispositivo',
        RutaNoEncontradaFailure() => 'ruta',
        DatosInvalidosFailure() ||
        AlmacenamientoFailure() ||
        DesconocidoFailure() => 'interno',
      };

      final clases = _constructoresSimples.map((c) => clasificar(c())).toSet();
      expect(clases, {
        'red',
        'auth',
        'negocio',
        'dispositivo',
        'ruta',
        'interno',
      });
    });
  });
}
