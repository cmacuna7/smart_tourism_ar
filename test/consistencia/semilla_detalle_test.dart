// Consistencia detallada de la semilla con docs/01, sección 1.3 (RF-02,
// RNF-07): ids, nombres, coordenadas dentro de Ecuador, fechas UTC, rutas de
// assets bien formadas y textos completos.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/coordenada.dart';
import 'package:smart_tourism_ar/core/utils/haversine.dart';
import 'package:smart_tourism_ar/features/atractivos/data/semilla/atractivos_semilla.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/contenido_ar.dart';

/// Nombres de docs/01, sección 1.3, por `atractivoId`.
const _nombres = <String, String>{
  'basilica_voto_nacional': 'Basílica del Voto Nacional',
  'iglesia_compania_jesus': 'Iglesia de la Compañía de Jesús',
  'monumento_independencia': 'Monumento a la Independencia (Plaza Grande)',
  'virgen_panecillo': 'Virgen del Panecillo',
  'mitad_del_mundo': 'Monumento a la Mitad del Mundo',
};

/// Caja aproximada de Ecuador continental (incluye margen).
const double _latMin = -5.1;
const double _latMax = 1.5;
const double _lonMin = -81.1;
const double _lonMax = -75.1;

final RegExp _patronAsset = RegExp(
  r'^assets/imagenes/atractivos/[a-z0-9_]+\.(jpg|jpeg|png|webp)$',
);
final RegExp _patronSlug = RegExp(r'^[a-z0-9_]{3,60}$');
final RegExp _marcadoresDePendiente = RegExp(
  r'todo|lorem|ipsum|xxx|tbd|por definir|pendiente',
  caseSensitive: false,
);

void main() {
  const plazaGrande = Coordenada(latitud: -0.2201, longitud: -78.5121);

  test('los nombres coinciden con docs/01, sección 1.3', () {
    for (final a in atractivosSemilla) {
      expect(a.nombre, _nombres[a.id], reason: a.id);
    }
  });

  test(
    'todos los ids son slugs válidos y únicos, y las etiquetas igualan al id',
    () {
      final ids = atractivosSemilla.map((a) => a.id).toList();
      expect(ids.toSet(), hasLength(5));
      for (final a in atractivosSemilla) {
        expect(a.id, matches(_patronSlug));
        expect(a.etiquetaModelo, a.id);
      }
      final nombres = atractivosSemilla.map((a) => a.nombre.toLowerCase());
      expect(nombres.toSet(), hasLength(5));
    },
  );

  test(
    'las coordenadas están dentro de Ecuador y con precisión de 4 decimales',
    () {
      for (final a in atractivosSemilla) {
        final c = a.ubicacion;
        expect(c.latitud, inInclusiveRange(_latMin, _latMax), reason: a.id);
        expect(c.longitud, inInclusiveRange(_lonMin, _lonMax), reason: a.id);
        expect(
          (c.latitud * 10000).roundToDouble() / 10000,
          c.latitud,
          reason: '${a.id}: más de 4 decimales',
        );
        expect(
          (c.longitud * 10000).roundToDouble() / 10000,
          c.longitud,
          reason: a.id,
        );
      }
    },
  );

  test(
    'cuatro atractivos están en Quito centro y Mitad del Mundo a unos 24 km',
    () {
      for (final a in atractivosSemilla) {
        final km = distanciaHaversineMetros(a.ubicacion, plazaGrande) / 1000;
        if (a.id == 'mitad_del_mundo') {
          expect(km, inInclusiveRange(20, 28), reason: a.id);
        } else {
          expect(km, lessThan(3), reason: a.id);
        }
      }
    },
  );

  test('las fechas son UTC y la misma fecha fija de la semilla', () {
    expect(kFechaSemillaUtc.isUtc, isTrue);
    for (final a in atractivosSemilla) {
      expect(a.fechaActualizacionUtc.isUtc, isTrue, reason: a.id);
      expect(a.fechaActualizacionUtc, kFechaSemillaUtc, reason: a.id);
    }
  });

  test(
    'las rutas de asset están bien formadas y su nombre de archivo es el id',
    () {
      for (final a in atractivosSemilla) {
        expect(a.imagenes, isNotEmpty, reason: a.id);
        final ordenes = a.imagenes.map((i) => i.orden).toList();
        expect(ordenes, List.generate(ordenes.length, (i) => i), reason: a.id);
        for (final imagen in a.imagenes) {
          final ruta = imagen.rutaAsset!;
          expect(ruta, matches(_patronAsset), reason: ruta);
          expect(ruta, isNot(contains('..')));
          expect(ruta, isNot(contains(' ')));
        }
        expect(
          a.imagenes.first.rutaAsset,
          startsWith('assets/imagenes/atractivos/${a.id}.'),
        );
      }
    },
  );

  test('la carpeta de imágenes está declarada como asset en pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();

    expect(pubspec, contains('assets/imagenes/atractivos/'));
  });

  test(
    'los textos están completos, recortados y sin marcadores de pendiente',
    () {
      for (final a in atractivosSemilla) {
        final textos = {
          'nombre': a.nombre,
          'descripcionHistorica': a.descripcionHistorica,
          'descripcionCultural': a.descripcionCultural,
          'textoNarracion': a.textoNarracion,
          'direccion': a.direccion ?? '',
          'ar.titulo': a.contenidoAr!.titulo,
        };
        for (final entrada in textos.entries) {
          final texto = entrada.value;
          expect(texto.trim(), isNotEmpty, reason: '${a.id}.${entrada.key}');
          expect(
            texto,
            texto.trim(),
            reason: '${a.id}.${entrada.key} con espacios laterales',
          );
          expect(
            texto,
            isNot(contains('  ')),
            reason: '${a.id}.${entrada.key} con doble espacio',
          );
          expect(
            texto,
            isNot(matches(_marcadoresDePendiente)),
            reason: '${a.id}.${entrada.key}',
          );
        }
        expect(a.descripcionHistorica.length, greaterThan(80), reason: a.id);
        expect(a.textoNarracion.length, greaterThan(80), reason: a.id);
        expect(a.descripcionHistorica.length, lessThanOrEqualTo(5000));
        expect(a.nombre.length, lessThanOrEqualTo(120));
      }
    },
  );

  test('el panel AR respeta los límites y cada dato es una frase no vacía', () {
    for (final a in atractivosSemilla) {
      final datos = a.contenidoAr!.datosClave;
      expect(datos, isNotEmpty, reason: a.id);
      expect(datos.length, lessThanOrEqualTo(kMaxDatosClaveAr), reason: a.id);
      expect(
        datos.toSet(),
        hasLength(datos.length),
        reason: '${a.id}: datos repetidos',
      );
      for (final dato in datos) {
        expect(dato.trim(), isNotEmpty);
        expect(dato.length, lessThanOrEqualTo(kMaxCaracteresDatoClaveAr));
      }
    }
  });

  test('metadatos: idioma es, versión 1, activos, categoría válida y dirección presente', () {
    for (final a in atractivosSemilla) {
      expect(a.idioma, 'es');
      expect(a.version, 1);
      expect(a.activo, isTrue);
      expect(CategoriaAtractivo.values, contains(a.categoria));
      expect(a.direccion, isNotNull, reason: a.id);
    }
  });

  test('la narración menciona el atractivo al que pertenece', () {
    for (final a in atractivosSemilla) {
      final palabrasClave = a.nombre
          .split(RegExp(r'[\s()]+'))
          .where((p) => p.length > 4)
          .map((p) => p.toLowerCase());
      final narracion = a.textoNarracion.toLowerCase();
      expect(
        palabrasClave.any(narracion.contains),
        isTrue,
        reason: '${a.id}: la narración no nombra el lugar',
      );
    }
  });
}
