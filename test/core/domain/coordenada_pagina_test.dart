import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/coordenada.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/pagina.dart';

double _valor(double v) => v;

void main() {
  group('Coordenada', () {
    test('acepta los extremos válidos', () {
      expect(
        Coordenada(latitud: _valor(-90), longitud: _valor(180)).latitud,
        -90,
      );
    });

    test('rechaza latitud o longitud fuera de rango', () {
      expect(
        () => Coordenada(latitud: _valor(90.1), longitud: 0),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => Coordenada(latitud: 0, longitud: _valor(-180.1)),
        throwsA(isA<AssertionError>()),
      );
    });

    test('tiene igualdad por valor', () {
      const a = Coordenada(latitud: 1, longitud: 2);
      const b = Coordenada(latitud: 1, longitud: 2);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a == const Coordenada(latitud: 1, longitud: 3), isFalse);
    });
  });

  test('Pagina sin cursor indica que no hay más', () {
    const pagina = Pagina<int>(elementos: [1, 2]);
    expect(pagina.cursorSiguiente, isNull);
    expect(pagina.elementos, [1, 2]);
  });
}
