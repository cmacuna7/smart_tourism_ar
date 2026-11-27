import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/utils/texto.dart';

void main() {
  test('pliega mayúsculas, tildes, diéresis y ñ', () {
    expect(plegarTexto('ÑAUPA'), 'naupa');
    expect(plegarTexto('Éxito'), 'exito');
    expect(plegarTexto('Pingüino Ántes ÍÓÚ'), 'pinguino antes iou');
  });

  test('no toca el resto de caracteres', () {
    expect(plegarTexto('100%_x-1'), '100%_x-1');
    expect(plegarTexto(''), '');
  });
}
