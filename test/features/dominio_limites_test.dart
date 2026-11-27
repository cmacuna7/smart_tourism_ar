// TC-084 / TC-085 / TC-119 (RNF-15): valores límite de entidades y value
// objects de `domain`. Dependen de que los `assert` estén activos (modo de
// prueba y debug). Cada límite se prueba por ambos lados.
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/coordenada.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/contenido_ar.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/imagen_atractivo.dart';
import 'package:smart_tourism_ar/features/auth/domain/entities/usuario.dart';
import 'package:smart_tourism_ar/features/favoritos/domain/entities/favorito.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/entities/reconocimiento.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/value_objects/configuracion_reconocimiento.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/value_objects/fotograma_imagen.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/value_objects/prediccion_imagen.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/value_objects/ventana_estabilidad.dart';
import 'package:smart_tourism_ar/features/rutas/domain/entities/ruta.dart';
import 'package:smart_tourism_ar/features/visitas/domain/entities/visita.dart';

final Matcher _rechaza = throwsA(isA<AssertionError>());

AtractivoTuristico _atractivo({
  String id = 'atractivo_uno',
  String nombre = 'Nombre',
  String historica = 'Historia',
  String cultural = '',
  String narracion = '',
  List<ImagenAtractivo> imagenes = const [],
  int version = 1,
  DateTime? fecha,
}) => AtractivoTuristico(
  id: id,
  nombre: nombre,
  descripcionHistorica: historica,
  descripcionCultural: cultural,
  categoria: CategoriaAtractivo.otro,
  ubicacion: const Coordenada(latitud: 0, longitud: 0),
  imagenes: imagenes,
  textoNarracion: narracion,
  idioma: 'es',
  activo: true,
  version: version,
  fechaActualizacionUtc: fecha ?? DateTime.utc(2026),
);

Reconocimiento _reconocimiento({
  String id = 'r1',
  String etiqueta = 'et',
  double confianza = 0.9,
  double umbral = 0.8,
  DateTime? fecha,
}) => Reconocimiento(
  id: id,
  usuarioId: 'u1',
  atractivoId: 'a1',
  etiqueta: etiqueta,
  confianza: confianza,
  umbralAplicado: umbral,
  versionModelo: '1.0.0',
  fechaUtc: fecha ?? DateTime.utc(2026),
);

Ruta _ruta({
  int distancia = 0,
  int duracion = 0,
  DateTime? fecha,
  String id = 'r',
}) => Ruta(
  id: id,
  atractivoDestinoId: 'a1',
  origen: const Coordenada(latitud: 0, longitud: 0),
  destino: const Coordenada(latitud: 1, longitud: 1),
  distanciaMetros: distancia,
  duracionSegundos: duracion,
  perfil: PerfilRuta.aPie,
  geometria: const [],
  fechaCalculoUtc: fecha ?? DateTime.utc(2026),
);

void main() {
  group('Coordenada', () {
    test('acepta exactamente los extremos y el cero', () {
      for (final lat in [-90.0, 0.0, 90.0]) {
        for (final lon in [-180.0, 0.0, 180.0]) {
          expect(Coordenada(latitud: lat, longitud: lon).latitud, lat);
        }
      }
    });

    test('rechaza el siguiente valor representable fuera del rango', () {
      expect(() => Coordenada(latitud: 90.00000001, longitud: 0), _rechaza);
      expect(() => Coordenada(latitud: -90.00000001, longitud: 0), _rechaza);
      expect(() => Coordenada(latitud: 0, longitud: 180.00000001), _rechaza);
      expect(() => Coordenada(latitud: 0, longitud: -180.00000001), _rechaza);
    });

    test('rechaza NaN e infinitos', () {
      for (final malo in [
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        expect(() => Coordenada(latitud: malo, longitud: 0), _rechaza);
        expect(() => Coordenada(latitud: 0, longitud: malo), _rechaza);
      }
    });

    test('igualdad y hash coherentes, también con -0.0', () {
      const a = Coordenada(latitud: 0, longitud: 0);
      const b = Coordenada(latitud: -0.0, longitud: -0.0);
      expect(a == b, isTrue);
      expect(
        a.hashCode,
        b.hashCode,
        reason: 'iguales deben tener el mismo hash',
      );
      expect(
        const Coordenada(latitud: 1, longitud: 2) ==
            const Coordenada(latitud: 2, longitud: 1),
        isFalse,
      );
      expect({a, b}, hasLength(1));
    });
  });

  group('ImagenAtractivo', () {
    test('combinaciones de asset y url', () {
      expect(ImagenAtractivo(orden: 0, rutaAsset: 'a.jpg').orden, 0);
      expect(ImagenAtractivo(orden: 9, url: 'https://x.ec/a').url, isNotNull);
      expect(
        ImagenAtractivo(orden: 1, rutaAsset: 'a', url: 'https://x.ec/a').orden,
        1,
      );
      expect(() => ImagenAtractivo(orden: 0), _rechaza);
    });

    test('el orden no puede ser negativo', () {
      expect(() => ImagenAtractivo(orden: -1, rutaAsset: 'a'), _rechaza);
      expect(ImagenAtractivo(orden: 0, rutaAsset: 'a').orden, 0);
    });

    test('la url debe empezar por https://', () {
      for (final mala in [
        'http://x.ec/a',
        'ftp://x.ec/a',
        'javascript:alert(1)',
        'x.ec/a',
        '//x.ec/a',
        ' https://x.ec/a',
        'HTTPS://x.ec/a',
        '',
      ]) {
        expect(
          () => ImagenAtractivo(orden: 0, url: mala),
          _rechaza,
          reason: mala,
        );
      }
    });

    test('una url inválida no se rescata por tener asset', () {
      expect(
        () => ImagenAtractivo(orden: 0, rutaAsset: 'a.jpg', url: 'http://x.ec'),
        _rechaza,
      );
    });
  });

  group('ContenidoAr', () {
    test('lista vacía válida; 5 datos válidos; 6 no', () {
      expect(
        ContenidoAr(titulo: 'T', datosClave: const []).datosClave,
        isEmpty,
      );
      expect(
        ContenidoAr(titulo: 'T', datosClave: List.filled(5, 'd')).datosClave,
        hasLength(5),
      );
      expect(
        () => ContenidoAr(titulo: 'T', datosClave: List.filled(6, 'd')),
        _rechaza,
      );
    });

    test('un dato de 140 caracteres sí; de 141 no; vacío sí', () {
      expect(
        ContenidoAr(titulo: 'T', datosClave: ['a' * 140]).datosClave,
        hasLength(1),
      );
      expect(() => ContenidoAr(titulo: 'T', datosClave: ['a' * 141]), _rechaza);
      expect(
        ContenidoAr(titulo: 'T', datosClave: const ['']).datosClave,
        hasLength(1),
      );
    });

    test('el título es obligatorio y el modelo 3D es opcional', () {
      expect(() => ContenidoAr(titulo: '', datosClave: const []), _rechaza);
      expect(
        ContenidoAr(
          titulo: 'T',
          datosClave: const [],
          modelo3dUrl: 'https://x.ec/m.glb',
        ).modelo3dUrl,
        isNotNull,
      );
    });
  });

  group('AtractivoTuristico', () {
    test('el id cumple ^[a-z0-9_]{3,60}\$ en sus bordes', () {
      expect(_atractivo(id: 'abc').id, 'abc');
      expect(_atractivo(id: '_' * 60).id, hasLength(60));
      expect(_atractivo(id: 'a_1').id, 'a_1');
      for (final malo in [
        '',
        'ab',
        'a' * 61,
        'Abc',
        'a-b',
        'a b',
        'ábc',
        'abc\n',
        'abc ',
        ' abc',
        'a.b',
        'a/b',
      ]) {
        expect(() => _atractivo(id: malo), _rechaza, reason: "'$malo'");
      }
    });

    test('nombre: 1 y 120 caracteres sí; vacío y 121 no', () {
      expect(_atractivo(nombre: 'a').nombre, 'a');
      expect(_atractivo(nombre: 'a' * 120).nombre, hasLength(120));
      expect(() => _atractivo(nombre: ''), _rechaza);
      expect(() => _atractivo(nombre: 'a' * 121), _rechaza);
    });

    test('descripción histórica: 1 y 5000 sí; vacía y 5001 no', () {
      expect(_atractivo(historica: 'a').descripcionHistorica, 'a');
      expect(
        _atractivo(historica: 'a' * 5000).descripcionHistorica,
        hasLength(5000),
      );
      expect(() => _atractivo(historica: ''), _rechaza);
      expect(() => _atractivo(historica: 'a' * 5001), _rechaza);
    });

    test('descripción cultural y narración: vacías sí; 5000 sí; 5001 no', () {
      expect(_atractivo().descripcionCultural, isEmpty);
      expect(_atractivo().textoNarracion, isEmpty);
      expect(
        _atractivo(cultural: 'a' * 5000).descripcionCultural,
        hasLength(5000),
      );
      expect(_atractivo(narracion: 'a' * 5000).textoNarracion, hasLength(5000));
      expect(() => _atractivo(cultural: 'a' * 5001), _rechaza);
      expect(() => _atractivo(narracion: 'a' * 5001), _rechaza);
    });

    test('imágenes: 0 y 10 sí; 11 no', () {
      List<ImagenAtractivo> n(int c) => [
        for (var i = 0; i < c; i++) ImagenAtractivo(orden: i, rutaAsset: 'a$i'),
      ];
      expect(_atractivo().imagenes, isEmpty);
      expect(_atractivo(imagenes: n(10)).imagenes, hasLength(10));
      expect(() => _atractivo(imagenes: n(11)), _rechaza);
      expect(kMaxImagenesAtractivo, 10);
    });

    test('versión: 1 sí; 0 y negativa no', () {
      expect(_atractivo().version, 1);
      expect(() => _atractivo(version: 0), _rechaza);
      expect(() => _atractivo(version: -1), _rechaza);
    });

    test('la fecha debe estar en UTC', () {
      expect(
        _atractivo(fecha: DateTime.utc(2026, 11, 26))
            .fechaActualizacionUtc
            .isUtc,
        isTrue,
      );
      expect(() => _atractivo(fecha: DateTime(2026, 11, 26)), _rechaza);
      expect(
        () => _atractivo(fecha: DateTime.now()),
        _rechaza,
        reason: 'DateTime.now() es hora local',
      );
    });
  });

  group('Usuario', () {
    Usuario crear({String id = 'u', String nombre = 'Ana', DateTime? fecha}) =>
        Usuario(
          id: id,
          nombre: nombre,
          correo: 'a@b.ec',
          rol: RolUsuario.administrador,
          fechaCreacionUtc: fecha ?? DateTime.utc(2026),
        );

    test('nombre de 1 y 80 caracteres sí; vacío y 81 no', () {
      expect(crear(nombre: 'a').nombre, 'a');
      expect(crear(nombre: 'a' * 80).nombre, hasLength(80));
      expect(() => crear(nombre: ''), _rechaza);
      expect(() => crear(nombre: 'a' * 81), _rechaza);
    });

    test('id vacío y fecha local no', () {
      expect(() => crear(id: ''), _rechaza);
      expect(() => crear(fecha: DateTime(2026)), _rechaza);
      expect(crear().rol, RolUsuario.administrador);
    });
  });

  group('Visita y Favorito', () {
    test('Visita: id vacío y fecha local no; los 3 orígenes sí', () {
      for (final origen in OrigenVisita.values) {
        expect(
          Visita(
            id: 'v',
            usuarioId: 'u',
            atractivoId: 'a',
            fechaUtc: DateTime.utc(2026),
            origen: origen,
          ).origen,
          origen,
        );
      }
      expect(
        () => Visita(
          id: '',
          usuarioId: 'u',
          atractivoId: 'a',
          fechaUtc: DateTime.utc(2026),
          origen: OrigenVisita.manual,
        ),
        _rechaza,
      );
      expect(
        () => Visita(
          id: 'v',
          usuarioId: 'u',
          atractivoId: 'a',
          fechaUtc: DateTime(2026),
          origen: OrigenVisita.manual,
        ),
        _rechaza,
      );
    });

    test('Favorito: ids vacíos y fecha local no', () {
      final utc = DateTime.utc(2026);
      expect(
        Favorito(usuarioId: 'u', atractivoId: 'a', fechaUtc: utc).usuarioId,
        'u',
      );
      expect(
        () => Favorito(usuarioId: '', atractivoId: 'a', fechaUtc: utc),
        _rechaza,
      );
      expect(
        () => Favorito(usuarioId: 'u', atractivoId: '', fechaUtc: utc),
        _rechaza,
      );
      expect(
        () => Favorito(
          usuarioId: 'u',
          atractivoId: 'a',
          fechaUtc: DateTime(2026),
        ),
        _rechaza,
      );
    });
  });

  group('Reconocimiento y reconocimiento (VOs)', () {
    test('confianza y umbral: 0 y 1 sí; -0.001, 1.001 y NaN no', () {
      expect(_reconocimiento(confianza: 0, umbral: 0).confianza, 0);
      expect(_reconocimiento(confianza: 1, umbral: 1).umbralAplicado, 1);
      for (final malo in [-0.001, 1.001, double.nan, double.infinity]) {
        expect(
          () => _reconocimiento(confianza: malo),
          _rechaza,
          reason: '$malo',
        );
        expect(() => _reconocimiento(umbral: malo), _rechaza, reason: '$malo');
      }
    });

    test('id y etiqueta vacíos y fecha local no', () {
      expect(() => _reconocimiento(id: ''), _rechaza);
      expect(() => _reconocimiento(etiqueta: ''), _rechaza);
      expect(() => _reconocimiento(fecha: DateTime(2026)), _rechaza);
    });

    test('PrediccionImagen: la segunda confianza no supera a la primera', () {
      expect(
        const PrediccionImagen(
          etiqueta: 'a',
          confianza: 0.5,
          confianzaSegunda: 0.5,
        ).confianzaSegunda,
        0.5,
      );
      expect(
        const PrediccionImagen(
          etiqueta: 'a',
          confianza: 0,
          confianzaSegunda: 0,
        ).confianza,
        0,
      );
      expect(
        () => PrediccionImagen(
          etiqueta: 'a',
          confianza: 0.5,
          confianzaSegunda: 0.51,
        ),
        _rechaza,
      );
      expect(
        () => PrediccionImagen(
          etiqueta: 'a',
          confianza: 1.01,
          confianzaSegunda: 0,
        ),
        _rechaza,
      );
      expect(
        () => PrediccionImagen(
          etiqueta: 'a',
          confianza: 0.5,
          confianzaSegunda: -0.1,
        ),
        _rechaza,
      );
      expect(
        () => PrediccionImagen(
          etiqueta: 'a',
          confianza: double.nan,
          confianzaSegunda: 0,
        ),
        _rechaza,
      );
    });

    test(
      'ConfiguracionReconocimiento: rangos de umbral, fotogramas y margen',
      () {
        expect(
          const ConfiguracionReconocimiento(umbralConfianza: 0).umbralConfianza,
          0,
        );
        expect(
          const ConfiguracionReconocimiento(umbralConfianza: 1).umbralConfianza,
          1,
        );
        expect(
          const ConfiguracionReconocimiento(fotogramasEstables: 1)
              .fotogramasEstables,
          1,
        );
        expect(
          const ConfiguracionReconocimiento(margenMinimo: 1).margenMinimo,
          1,
        );
        expect(
          () => ConfiguracionReconocimiento(umbralConfianza: -0.01),
          _rechaza,
        );
        expect(
          () => ConfiguracionReconocimiento(umbralConfianza: 1.01),
          _rechaza,
        );
        expect(
          () => ConfiguracionReconocimiento(fotogramasEstables: 0),
          _rechaza,
        );
        expect(
          () => ConfiguracionReconocimiento(margenMinimo: -0.01),
          _rechaza,
        );
        expect(() => ConfiguracionReconocimiento(margenMinimo: 1.01), _rechaza);
      },
    );

    test('FotogramaImagen: dimensiones y rotaciones válidas', () {
      FotogramaImagen crear({int ancho = 1, int alto = 1, int rotacion = 0}) =>
          FotogramaImagen(
            bytes: Uint8List(1),
            ancho: ancho,
            alto: alto,
            formato: FormatoPixel.rgba8888,
            rotacionGrados: rotacion,
          );
      for (final r in kRotacionesValidas) {
        expect(crear(rotacion: r).rotacionGrados, r);
      }
      for (final r in [-90, 1, 45, 360, 450]) {
        expect(() => crear(rotacion: r), _rechaza, reason: 'rotación $r');
      }
      expect(() => crear(ancho: 0), _rechaza);
      expect(() => crear(alto: 0), _rechaza);
      expect(() => crear(ancho: -1), _rechaza);
    });

    test('VentanaEstabilidad: 0 consecutivos sí; negativo no', () {
      expect(const VentanaEstabilidad().consecutivos, 0);
      expect(
        const VentanaEstabilidad(etiqueta: 'a', consecutivos: 3).etiqueta,
        'a',
      );
      expect(() => VentanaEstabilidad(consecutivos: -1), _rechaza);
    });
  });

  group('Ruta', () {
    test('distancia y duración: 0 sí; -1 no', () {
      expect(_ruta().distanciaMetros, 0);
      expect(() => _ruta(distancia: -1), _rechaza);
      expect(() => _ruta(duracion: -1), _rechaza);
    });

    test('id vacío y fecha local no; geometría vacía sí', () {
      expect(() => _ruta(id: ''), _rechaza);
      expect(() => _ruta(fecha: DateTime(2026)), _rechaza);
      expect(_ruta().geometria, isEmpty);
      expect(_ruta().usuarioId, isNull);
    });
  });
}
