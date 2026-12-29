import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';

void main() {
  group('mensajePendientesDialogo', () {
    test('distingue singular y plural', () {
      expect(mensajePendientesDialogo(1), contains('1 operación sin'));
      expect(mensajePendientesDialogo(4), contains('4 operaciones sin'));
    });
  });

  test('saludoUsuario forma "Hola, nombre"', () {
    expect(saludoUsuario('Ana'), 'Hola, Ana');
  });
}
