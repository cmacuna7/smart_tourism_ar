import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/contenido_ar.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/imagen_atractivo.dart';

import '../../../fakes/datos_prueba.dart';

/// Evita que el analizador trate las llamadas como constantes.
T _v<T>(T valor) => valor;

void main() {
  group('ImagenAtractivo', () {
    test('acepta solo asset, solo url https o ambos', () {
      expect(ImagenAtractivo(orden: 0, rutaAsset: 'a.jpg').url, isNull);
      expect(
        ImagenAtractivo(orden: 0, url: 'https://x.ec/a.jpg').rutaAsset,
        isNull,
      );
    });

    test('exige al menos uno de rutaAsset o url', () {
      expect(() => ImagenAtractivo(orden: 0), throwsA(isA<AssertionError>()));
    });

    test('la url debe ser https y el orden no negativo', () {
      expect(
        () => ImagenAtractivo(orden: 0, url: _v('http://x.ec/a.jpg')),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => ImagenAtractivo(orden: _v(-1), rutaAsset: 'a.jpg'),
        throwsA(isA<AssertionError>()),
      );
    });
  });

  group('ContenidoAr', () {
    test('acepta hasta 5 datos de hasta 140 caracteres', () {
      final contenido = ContenidoAr(
        titulo: 'T',
        datosClave: List.filled(
          kMaxDatosClaveAr,
          'a' * kMaxCaracteresDatoClaveAr,
        ),
      );
      expect(contenido.datosClave, hasLength(5));
    });

    test('rechaza título vacío, demasiados datos y datos largos', () {
      expect(
        () => ContenidoAr(titulo: '', datosClave: []),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => ContenidoAr(titulo: 'T', datosClave: List.filled(6, 'a')),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => ContenidoAr(titulo: 'T', datosClave: ['a' * 141]),
        throwsA(isA<AssertionError>()),
      );
    });
  });

  group('AtractivoTuristico', () {
    test('se construye con datos válidos', () {
      final atractivo = atractivoPrueba();
      expect(atractivo.id, 'atractivo_uno');
      expect(atractivo.version, 1);
    });

    AtractivoTuristico construir({
      String id = 'atractivo_uno',
      String nombre = 'N',
      String historica = 'H',
      int version = 1,
      DateTime? fecha,
      int imagenes = 0,
    }) => AtractivoTuristico(
      id: id,
      nombre: nombre,
      descripcionHistorica: historica,
      descripcionCultural: '',
      categoria: CategoriaAtractivo.otro,
      ubicacion: atractivoPrueba().ubicacion,
      imagenes: [
        for (var i = 0; i < imagenes; i++)
          ImagenAtractivo(orden: i, rutaAsset: 'a$i.jpg'),
      ],
      textoNarracion: '',
      idioma: 'es',
      activo: true,
      version: version,
      fechaActualizacionUtc: fecha ?? DateTime.utc(2026),
    );

    test('rechaza ids que no cumplen el slug', () {
      for (final id in ['AB', 'ab', 'con espacio', 'Mayuscula_x', 'a' * 61]) {
        expect(
          () => construir(id: id),
          throwsA(isA<AssertionError>()),
          reason: id,
        );
      }
    });

    test('rechaza nombre vacío o largo y descripción histórica vacía', () {
      expect(() => construir(nombre: ''), throwsA(isA<AssertionError>()));
      expect(
        () => construir(nombre: 'a' * 121),
        throwsA(isA<AssertionError>()),
      );
      expect(() => construir(historica: ''), throwsA(isA<AssertionError>()));
    });

    test('rechaza versión menor que 1, fecha local y más de 10 imágenes', () {
      expect(() => construir(version: 0), throwsA(isA<AssertionError>()));
      expect(
        () => construir(fecha: DateTime(2026)),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => construir(imagenes: kMaxImagenesAtractivo + 1),
        throwsA(isA<AssertionError>()),
      );
    });
  });
}
