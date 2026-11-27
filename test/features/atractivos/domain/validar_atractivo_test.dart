import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/validaciones/validar_atractivo.dart';

import '../../../fakes/datos_prueba.dart';

CandidatoAtractivo _valido({
  String id = 'atractivo_uno',
  String nombre = 'Nombre',
  String historica = 'Historia',
  String cultural = '',
  String narracion = '',
  List<ImagenCandidata>? imagenes,
  double latitud = -0.2,
  double longitud = -78.5,
}) => CandidatoAtractivo(
  id: id,
  nombre: nombre,
  descripcionHistorica: historica,
  descripcionCultural: cultural,
  textoNarracion: narracion,
  imagenes:
      imagenes ?? const [(orden: 0, rutaAsset: 'assets/a.jpg', url: null)],
  latitud: latitud,
  longitud: longitud,
);

void main() {
  test('un atractivo válido no tiene errores', () {
    expect(validarAtractivo(_valido()), isEmpty);
    expect(
      validarAtractivo(CandidatoAtractivo.deEntidad(atractivoPrueba())),
      isEmpty,
    );
  });

  group('id', () {
    test('acepta el patrón ^[a-z0-9_]{3,60}\$ en sus límites', () {
      expect(validarAtractivo(_valido(id: 'abc')), isEmpty);
      expect(validarAtractivo(_valido(id: 'a' * 60)), isEmpty);
      expect(validarAtractivo(_valido(id: 'a_1')), isEmpty);
    });

    test('rechaza cortos, largos, mayúsculas, guiones y vacío', () {
      for (final id in ['ab', 'a' * 61, 'Abc', 'a-b', 'a b', '', 'ñandú']) {
        expect(validarAtractivo(_valido(id: id)), contains('id'), reason: id);
      }
    });
  });

  group('textos', () {
    test('nombre: 1..120 y no vacío tras recortar', () {
      expect(validarAtractivo(_valido(nombre: 'N')), isEmpty);
      expect(
        validarAtractivo(_valido(nombre: 'n' * kMaxNombreAtractivo)),
        isEmpty,
      );
      for (final nombre in ['', '   ', 'n' * (kMaxNombreAtractivo + 1)]) {
        expect(validarAtractivo(_valido(nombre: nombre)), contains('nombre'));
      }
    });

    test('descripcionHistorica: 1..5000 y no vacía tras recortar', () {
      expect(
        validarAtractivo(_valido(historica: 'h' * kMaxTextoAtractivo)),
        isEmpty,
      );
      for (final texto in ['', '  ', 'h' * (kMaxTextoAtractivo + 1)]) {
        expect(
          validarAtractivo(_valido(historica: texto)),
          contains('descripcionHistorica'),
        );
      }
    });

    test('descripcionCultural y textoNarracion: vacío válido, máximo 5000', () {
      expect(
        validarAtractivo(
          _valido(
            cultural: 'c' * kMaxTextoAtractivo,
            narracion: 'n' * kMaxTextoAtractivo,
          ),
        ),
        isEmpty,
      );
      final errores = validarAtractivo(
        _valido(
          cultural: 'c' * (kMaxTextoAtractivo + 1),
          narracion: 'n' * (kMaxTextoAtractivo + 1),
        ),
      );
      expect(
        errores.keys,
        containsAll(['descripcionCultural', 'textoNarracion']),
      );
    });
  });

  group('imágenes', () {
    test('hasta $kMaxImagenesAtractivo; una más es error', () {
      List<ImagenCandidata> n(int cantidad) => [
        for (var i = 0; i < cantidad; i++)
          (orden: i, rutaAsset: 'assets/$i.jpg', url: null),
      ];
      expect(
        validarAtractivo(_valido(imagenes: n(kMaxImagenesAtractivo))),
        isEmpty,
      );
      expect(
        validarAtractivo(_valido(imagenes: n(kMaxImagenesAtractivo + 1))),
        contains('imagenes'),
      );
    });

    test('sin imágenes es válido', () {
      expect(validarAtractivo(_valido(imagenes: const [])), isEmpty);
    });

    test('exige rutaAsset no vacío o url https', () {
      expect(
        validarAtractivo(
          _valido(
            imagenes: const [
              (orden: 0, rutaAsset: null, url: 'https://x.ec/a'),
            ],
          ),
        ),
        isEmpty,
      );
      final invalidas = <ImagenCandidata>[
        (orden: 0, rutaAsset: null, url: null),
        (orden: 0, rutaAsset: '', url: null),
        (orden: 0, rutaAsset: '  ', url: null),
        (orden: 0, rutaAsset: null, url: 'http://x.ec/a'),
        (orden: 0, rutaAsset: null, url: 'HTTPS://x.ec/a'),
        (orden: 0, rutaAsset: null, url: 'https://'),
        (orden: 0, rutaAsset: 'assets/a.jpg', url: 'ftp://x.ec/a'),
      ];
      for (final imagen in invalidas) {
        expect(
          validarAtractivo(_valido(imagenes: [imagen])),
          contains('imagenes'),
          reason: '$imagen',
        );
      }
    });

    test('el orden debe ser >= 0 y único', () {
      expect(
        validarAtractivo(
          _valido(imagenes: const [(orden: -1, rutaAsset: 'a', url: null)]),
        ),
        contains('imagenes'),
      );
      expect(
        validarAtractivo(
          _valido(
            imagenes: const [
              (orden: 0, rutaAsset: 'a', url: null),
              (orden: 0, rutaAsset: 'b', url: null),
            ],
          ),
        ),
        contains('imagenes'),
      );
    });
  });

  group('coordenadas', () {
    test('acepta los extremos', () {
      expect(validarAtractivo(_valido(latitud: 90, longitud: 180)), isEmpty);
      expect(validarAtractivo(_valido(latitud: -90, longitud: -180)), isEmpty);
    });

    test('rechaza fuera de rango, NaN e infinito', () {
      for (final lat in [90.0001, -90.0001, double.nan, double.infinity]) {
        expect(
          validarAtractivo(_valido(latitud: lat)),
          contains('latitud'),
          reason: '$lat',
        );
      }
      for (final lon in [
        180.0001,
        -180.0001,
        double.nan,
        double.negativeInfinity,
      ]) {
        expect(
          validarAtractivo(_valido(longitud: lon)),
          contains('longitud'),
          reason: '$lon',
        );
      }
    });
  });

  test('reúne varios errores a la vez, uno por campo', () {
    final errores = validarAtractivo(
      _valido(id: 'X', nombre: '', latitud: double.nan),
    );
    expect(errores.keys, containsAll(['id', 'nombre', 'latitud']));
    expect(errores.values.every((m) => m.isNotEmpty), isTrue);
  });
}
