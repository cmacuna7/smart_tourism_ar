// Precarga del arranque (CLAUDE.md sección 8): primera ejecución sin red.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/core/logging/registro.dart';
import 'package:smart_tourism_ar/features/atractivos/data/datasources/local/metadatos_sync_local_datasource.dart';
import 'package:smart_tourism_ar/features/atractivos/data/semilla/atractivos_semilla.dart';
import 'package:smart_tourism_ar/features/atractivos/data/semilla/precarga_semilla.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/value_objects/filtro_catalogo.dart';

import '../fakes/datos_prueba.dart';
import '../fakes/entorno_bd.dart';

void main() {
  late EntornoBd entorno;
  final eventos = <String>[];
  late void Function(String, {required int nivel, String nombre}) original;

  setUp(() {
    original = Registro.sumidero;
    Registro.sumidero = (m, {required nivel, nombre = ''}) => eventos.add(m);
    eventos.clear();
  });
  tearDown(() async {
    Registro.sumidero = original;
    await entorno.cerrar();
  });

  Future<bool> precargar() =>
      precargarSemillaSiVacio(entorno.atractivos, kAhoraPrueba);

  test('BD vacía: se cargan los 5 atractivos sin tocar el cursor', () async {
    entorno = await EntornoBd.crear(atractivos: []);

    expect(await precargar(), isTrue);

    final catalogo = await entorno.atractivos.obtenerCatalogo(
      const FiltroCatalogo(),
    );
    expect(catalogo, hasLength(5));
    expect(
      await entorno.metadatos.leerFecha(kClaveCursorCatalogo),
      isNull,
      reason: 'la semilla no debe fijar cursor',
    );
  });

  test('BD con datos: no cambia nada', () async {
    entorno = await EntornoBd.crear(); // un atractivo de prueba

    expect(await precargar(), isFalse);

    final filas = await entorno.filas(TablaAtractivo.tabla);
    expect(filas, hasLength(1));
    expect(filas.single[TablaAtractivo.id], 'atractivo_uno');
  });

  test('datos remotos más nuevos no se pisan', () async {
    final remoto = atractivoPrueba(
      id: 'basilica_voto_nacional',
      nombre: 'Remoto nuevo',
      version: 7,
      fecha: DateTime.utc(2026, 12),
    );
    entorno = await EntornoBd.crear(atractivos: [remoto]);

    await precargar();

    final a = await entorno.atractivos.obtenerPorId('basilica_voto_nacional');
    expect(a!.nombre, 'Remoto nuevo');
    expect(await entorno.filas(TablaAtractivo.tabla), hasLength(1));
  });

  test('una baja lógica no resucita', () async {
    final baja = atractivoPrueba(
      id: 'basilica_voto_nacional',
      activo: false,
      version: 2,
    );
    entorno = await EntornoBd.crear(atractivos: [baja]);

    expect(await precargar(), isFalse);

    final activos = await entorno.atractivos.obtenerCatalogo(
      const FiltroCatalogo(),
    );
    expect(activos, isEmpty);
  });

  test('idempotente en dos arranques seguidos', () async {
    entorno = await EntornoBd.crear(atractivos: []);

    expect(await precargar(), isTrue);
    expect(await precargar(), isFalse);

    expect(await entorno.filas(TablaAtractivo.tabla), hasLength(5));
    expect(await entorno.filas(TablaAtractivoImagen.tabla), hasLength(5));
  });

  test('un fallo de la precarga no lanza y se registra', () async {
    entorno = await EntornoBd.crear(atractivos: []);
    await entorno.db.close();

    expect(await precargar(), isFalse);
    expect(eventos.single, contains('semilla.precarga_fallida'));
    entorno = await EntornoBd.crear(atractivos: []); // para tearDown
  });

  test('el refresco remoto posterior actualiza por id sin duplicar', () async {
    entorno = await EntornoBd.crear(atractivos: []);
    await precargar();

    final nuevo = atractivoPrueba(
      id: 'basilica_voto_nacional',
      nombre: 'Basílica actualizada',
      version: 2,
      etiquetaModelo: 'basilica_voto_nacional',
    );
    final resumen = await entorno.atractivos.aplicarLote(
      [nuevo],
      sincronizadoUtc: kAhoraPrueba,
      cursorUtc: kAhoraPrueba,
    );

    expect(resumen.actualizados, 1);
    expect(await entorno.filas(TablaAtractivo.tabla), hasLength(5));
    final a = await entorno.atractivos.obtenerPorId('basilica_voto_nacional');
    expect(a!.nombre, 'Basílica actualizada');
  });

  group('semilla y assets', () {
    final declaradas = [
      for (final l in File('pubspec.yaml').readAsLinesSync())
        if (RegExp(r'^\s+-\s+assets/').hasMatch(l))
          l.trim().substring(2).trim(),
    ];

    test(
      'cada rutaAsset existe en disco y está bajo una carpeta declarada',
      () {
        for (final a in atractivosSemilla) {
          for (final imagen in a.imagenes) {
            final ruta = imagen.rutaAsset!;
            expect(File(ruta).existsSync(), isTrue, reason: ruta);
            expect(ruta, endsWith('${a.id}.jpg'));
            expect(
              declaradas.any((d) => d.endsWith('/') && ruta.startsWith(d)),
              isTrue,
              reason: '$ruta no está bajo una carpeta de assets declarada',
            );
          }
        }
      },
    );
  });
}
