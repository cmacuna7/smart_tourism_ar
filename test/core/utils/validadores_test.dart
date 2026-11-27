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
