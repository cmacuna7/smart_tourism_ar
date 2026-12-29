// RNF-11 / TC-111: los logs no llevan datos personales.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/logging/registro.dart';

void main() {
  late List<String> mensajes;
  late void Function(String, {required int nivel, String nombre}) original;

  setUp(() {
    mensajes = [];
    original = Registro.sumidero;
    Registro.sumidero = (m, {required nivel, nombre = ''}) => mensajes.add(m);
  });
  tearDown(() => Registro.sumidero = original);

  test('redacta las claves sensibles', () {
    Registro.aviso(
      'evento',
      campos: {
        'correo': 'ana@correo.ec',
        'token': 'abc123',
        'uid': 'u-secreto',
        'lat': -0.2150,
        'tipo': 'FormatException',
      },
    );

    final salida = mensajes.single;
    expect(salida, isNot(contains('ana@correo.ec')));
    expect(salida, isNot(contains('abc123')));
    expect(salida, isNot(contains('u-secreto')));
    expect(salida, isNot(contains('-0.215')));
    expect(salida, contains('FormatException'));
    expect(salida, contains(kValorRedactado));
  });

  test('B-10: redacta por nombre normalizado, sin importar mayúsculas ni '
      'separadores', () {
    final claves = [
      'usuario_id',
      'UsuarioId',
      'USUARIO-ID',
      'Correo',
      'E_mail',
      'nombre',
      'Origen',
      'coordenada',
      'Token',
      'contrasena',
      'PASSWORD',
      'latitud',
      'Longitud',
    ];

    final redactado = Registro.redactar({for (final c in claves) c: 'secreto'});

    expect(redactado.values.toSet(), {kValorRedactado});
  });

  test('B-10: recorre mapas y listas anidados', () {
    final redactado = Registro.redactar({
      'tipo': 'Error',
      'detalle': {
        'usuario_id': 'u-1',
        'interno': {'Correo': 'a@b.c', 'ok': 7},
      },
      'lista': [
        {'token': 'abc'},
        'texto',
      ],
    });

    final texto = redactado.toString();
    expect(texto, isNot(contains('u-1')));
    expect(texto, isNot(contains('a@b.c')));
    expect(texto, isNot(contains('abc')));
    expect(texto, contains('Error'));
    expect(texto, contains('ok: 7'));
    expect(texto, contains('texto'));
  });

  test('B-10: redacta por fragmento, ñ, colecciones y Set anidados', () {
    final redactado = Registro.redactar({
      'origen_latitud': -0.22,
      'idToken': 'secreto1',
      'accessToken': 'secreto2',
      'contraseña': 'secreto3',
      'coordenadas': [1, 2],
      'lat': 1.5,
      'uid': 'u-9',
      'nombre': 'Ana',
      'anidado': {
        {'idToken': 'secreto4', 'ok': 1},
        {'x': 'visible'},
      },
      'codigo': 'permission-denied',
    });

    final texto = redactado.toString();
    expect(texto, isNot(contains('secreto')));
    for (final k in [
      'origen_latitud',
      'idToken',
      'accessToken',
      'contraseña',
      'coordenadas',
      'lat',
      'uid',
      'nombre',
    ]) {
      expect(redactado[k], kValorRedactado, reason: k);
    }
    expect(texto, contains('visible'));
    expect(texto, contains('ok: 1'));
    expect(redactado['codigo'], 'permission-denied');
  });

  test(
    'un nombre que solo empieza por lat no se redacta (p. ej. latencia)',
    () {
      expect(Registro.redactar({'latenciaMs': 40})['latenciaMs'], 40);
    },
  );

  test('info, aviso y error usan niveles crecientes', () {
    final niveles = <int>[];
    Registro.sumidero = (m, {required nivel, nombre = ''}) =>
        niveles.add(nivel);

    Registro.info('a');
    Registro.aviso('b');
    Registro.error('c');

    expect(niveles, orderedEquals([...niveles]..sort()));
    expect(niveles.toSet(), hasLength(3));
  });

  test('el sumidero por defecto no lanza', () {
    Registro.sumidero = original;

    expect(() => Registro.info('evento', campos: {'a': 1}), returnsNormally);
  });
}
