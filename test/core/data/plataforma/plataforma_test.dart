import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/data/plataforma/generador_ids_uuid.dart';
import 'package:smart_tourism_ar/core/data/plataforma/reloj_sistema.dart';

void main() {
  test('RelojSistema devuelve la hora actual en UTC', () {
    final antes = DateTime.now().toUtc();
    final ahora = const RelojSistema().ahoraUtc();
    expect(ahora.isUtc, isTrue);
    expect(ahora.difference(antes).inSeconds.abs(), lessThan(5));
  });

  test('GeneradorIdsUuid produce UUID v4 distintos', () {
    final generador = GeneradorIdsUuid();
    final a = generador.nuevo();
    final b = generador.nuevo();
    final v4 = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    );
    expect(a, matches(v4));
    expect(b, matches(v4));
    expect(a, isNot(b));
  });
}
