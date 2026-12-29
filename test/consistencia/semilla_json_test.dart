// El JSON que consume tool/semilla/sembrar.js se genera desde la semilla de la
// app: si difieren, hay que volver a ejecutar `dart run tool/semilla/generar_json.dart`.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/semilla/generar_json.dart';

String _normalizar(String texto) => texto.replaceAll('\r\n', '\n');

void main() {
  test('tool/semilla/atractivos.json coincide con la semilla de la app', () {
    final versionado = File(kRutaJsonSemilla).readAsStringSync();

    expect(_normalizar(versionado), _normalizar(generarJsonSemilla()));
  });
}
