// docs/03, sección 5.3: cada atractivo del modelo debe existir en la semilla y
// su etiquetaModelo coincidir con la etiqueta. Fuente: docs/01, sección 1.3.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/coordenada.dart';
import 'package:smart_tourism_ar/features/atractivos/data/models/atractivo_model.dart';
import 'package:smart_tourism_ar/features/atractivos/data/semilla/atractivos_semilla.dart';
import 'package:smart_tourism_ar/features/atractivos/data/semilla/precarga_semilla.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/contenido_ar.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/value_objects/filtro_catalogo.dart';

import '../fakes/datos_prueba.dart';
import '../fakes/entorno_bd.dart';

const _esperados = <String, Coordenada>{
  'basilica_voto_nacional': Coordenada(latitud: -0.2150, longitud: -78.5075),
  'iglesia_compania_jesus': Coordenada(latitud: -0.2208, longitud: -78.5137),
  'monumento_independencia': Coordenada(latitud: -0.2201, longitud: -78.5121),
  'virgen_panecillo': Coordenada(latitud: -0.2289, longitud: -78.5186),
  'mitad_del_mundo': Coordenada(latitud: -0.0022, longitud: -78.4558),
};

void main() {
  test('la semilla contiene exactamente los 5 atractivos de Quito', () {
    expect(atractivosSemilla.map((a) => a.id).toSet(), _esperados.keys.toSet());
    expect(atractivosSemilla, hasLength(5));
  });

  test('coordenadas y etiquetas coinciden con docs/01 y docs/03', () {
    for (final a in atractivosSemilla) {
      expect(a.ubicacion, _esperados[a.id], reason: a.id);
      expect(a.etiquetaModelo, a.id, reason: a.id);
    }
  });

  test('cada atractivo tiene contenido completo y en español', () {
    for (final a in atractivosSemilla) {
      expect(a.idioma, 'es');
      expect(a.activo, isTrue);
      expect(a.version, 1);
      expect(a.fechaActualizacionUtc, kFechaSemillaUtc);
      expect(a.descripcionHistorica, isNotEmpty, reason: a.id);
      expect(a.descripcionCultural, isNotEmpty, reason: a.id);
      expect(a.textoNarracion, isNotEmpty, reason: a.id);
      final ar = a.contenidoAr!;
      expect(ar.titulo, isNotEmpty);
      expect(ar.datosClave, isNotEmpty);
      expect(ar.datosClave.length, lessThanOrEqualTo(kMaxDatosClaveAr));
    }
  });

  test('las imágenes son assets bajo assets/imagenes/atractivos/', () {
    for (final a in atractivosSemilla) {
      final imagen = a.imagenes.single;
      expect(imagen.orden, 0);
      expect(imagen.rutaAsset, startsWith('assets/imagenes/atractivos/'));
      expect(imagen.url, isNull);
    }
  });

  test('las etiquetas son únicas', () {
    final etiquetas = atractivosSemilla.map((a) => a.etiquetaModelo);
    expect(etiquetas.toSet(), hasLength(etiquetas.length));
  });

  group('precarga en SQLite', () {
    late EntornoBd entorno;

    setUp(() async => entorno = await EntornoBd.crear(atractivos: []));
    tearDown(() => entorno.cerrar());

    test('carga los 5 atractivos y es idempotente', () async {
      final primera = await precargarSemilla(entorno.atractivos, kAhoraPrueba);
      final segunda = await precargarSemilla(entorno.atractivos, kAhoraPrueba);

      expect(primera.nuevos, 5);
      expect((segunda.nuevos, segunda.actualizados), (0, 0));
      expect(await entorno.filas(TablaAtractivo.tabla), hasLength(5));
      expect(await entorno.filas(TablaAtractivoImagen.tabla), hasLength(5));
    });

    test('el catálogo leído coincide con la semilla', () async {
      await precargarSemilla(entorno.atractivos, kAhoraPrueba);

      final catalogo = await entorno.atractivos.obtenerCatalogo(
        const FiltroCatalogo(),
      );

      expect(catalogo, hasLength(5));
      final basilica = catalogo.firstWhere(
        (a) => a.id == 'basilica_voto_nacional',
      );
      final original = atractivosSemilla.first;
      expect(basilica.nombre, original.nombre);
      expect(basilica.textoNarracion, original.textoNarracion);
      expect(
        basilica.contenidoAr?.datosClave,
        original.contenidoAr?.datosClave,
      );
      expect(
        AtractivoModel.imagenesAMaps(basilica)
            .single[TablaAtractivoImagen.rutaAsset],
        original.imagenes.single.rutaAsset,
      );
    });
  });
}
