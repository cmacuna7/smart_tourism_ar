import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/tipo_permiso.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';

void main() {
  group('Resultado', () {
    test('when ejecuta la rama exito con el valor', () {
      const Resultado<int> resultado = Exito(42);

      final texto = resultado.when(
        exito: (valor) => 'ok $valor',
        fallo: (failure) => 'fallo',
      );

      expect(texto, 'ok 42');
    });

    test('when ejecuta la rama fallo con el failure', () {
      const Resultado<int> resultado = Fallo(SinConexionFailure());

      final texto = resultado.when(
        exito: (valor) => 'ok',
        fallo: (failure) => failure.mensaje,
      );

      expect(texto, 'Sin conexión a internet');
    });

    test('permite discriminar con pattern matching exhaustivo', () {
      const Resultado<String> resultado = Exito('dato');

      final salida = switch (resultado) {
        Exito(:final valor) => valor,
        Fallo(:final failure) => failure.mensaje,
      };

      expect(salida, 'dato');
    });
  });

  group('Failure', () {
    test('cada subtipo expone un mensaje apto para el usuario', () {
      const failures = <Failure>[
        SinConexionFailure(),
        TiempoAgotadoFailure(),
        ServicioNoDisponibleFailure(),
        LimiteDeUsoFailure(),
        CredencialesInvalidasFailure(),
        UsuarioYaExisteFailure(),
        DemasiadosIntentosFailure(),
        ValidacionFailure({}),
        NoAutorizadoFailure(),
        NoEncontradoFailure(),
        ConflictoFailure(),
        PermisoDenegadoFailure(TipoPermiso.camara, permanente: false),
        UbicacionNoDisponibleFailure(),
        ModeloNoDisponibleFailure(),
        RutaNoEncontradaFailure(),
        DatosInvalidosFailure(),
        AlmacenamientoFailure(),
        DesconocidoFailure(),
      ];

      for (final failure in failures) {
        expect(failure.mensaje, isNotEmpty);
      }
    });

    test('las credenciales inválidas usan un mensaje único', () {
      expect(
        const CredencialesInvalidasFailure().mensaje,
        'Correo o contraseña incorrectos',
      );
    });

    test('ValidacionFailure conserva los errores por campo', () {
      const failure = ValidacionFailure({'correo': 'Correo inválido'});

      expect(failure.errores['correo'], 'Correo inválido');
    });

    test('PermisoDenegadoFailure indica el permiso y si es permanente', () {
      const failure = PermisoDenegadoFailure(
        TipoPermiso.ubicacion,
        permanente: true,
      );

      expect(failure.permiso, TipoPermiso.ubicacion);
      expect(failure.permanente, isTrue);
    });
  });
}
