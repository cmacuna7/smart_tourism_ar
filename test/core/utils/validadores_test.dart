import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/utils/validadores.dart';

void main() {
  group('validarNombreUsuario', () {
    test('acepta nombres de 1 a 80 caracteres', () {
      expect(validarNombreUsuario('Ana'), isNull);
      expect(validarNombreUsuario('a' * kLongitudMaximaNombre), isNull);
    });

    test('rechaza vacío, solo espacios y demasiado largo', () {
      expect(validarNombreUsuario(''), isNotNull);
      expect(validarNombreUsuario('   '), isNotNull);
      expect(
        validarNombreUsuario('a' * (kLongitudMaximaNombre + 1)),
        isNotNull,
      );
    });
  });

  group('validarCorreo', () {
    test('I-5: admite 254 caracteres y rechaza 255', () {
      const resto = '@correo.ec';
      final en254 = '${'a' * (254 - resto.length)}$resto';
      expect(en254.length, 254);
      expect(validarCorreo(en254), isNull);
      expect(validarCorreo('a$en254'), 'Correo no válido');
    });

    test('acepta un correo válido', () {
      expect(validarCorreo('ana@correo.ec'), isNull);
    });

    test('rechaza vacío y formatos inválidos', () {
      expect(validarCorreo(''), isNotNull);
      expect(validarCorreo('ana'), isNotNull);
      expect(validarCorreo('ana@correo'), isNotNull);
      expect(validarCorreo('a na@correo.ec'), isNotNull);
    });
  });

  group('contraseñas', () {
    test('la nueva requiere al menos 8 caracteres', () {
      expect(validarContrasenaNueva('1234567'), isNotNull);
      expect(validarContrasenaNueva('12345678'), isNull);
    });

    test('al iniciar sesión solo se exige que exista', () {
      expect(validarContrasenaPresente(''), isNotNull);
      expect(validarContrasenaPresente('x'), isNull);
    });
  });

  test('reunirErrores descarta los campos válidos', () {
    expect(reunirErrores({'a': null, 'b': 'mal'}), {'b': 'mal'});
  });
}
