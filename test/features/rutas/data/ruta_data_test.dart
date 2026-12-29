import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/coordenada.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/rutas/data/datasources/remote/ruta_remote_datasource.dart';
import 'package:smart_tourism_ar/features/rutas/data/models/ruta_model.dart';
import 'package:smart_tourism_ar/features/rutas/data/repositories/ruta_repository_impl.dart';
import 'package:smart_tourism_ar/features/rutas/domain/entities/ruta.dart';
import 'package:smart_tourism_ar/features/rutas/domain/value_objects/solicitud_ruta.dart';

import '../../../fakes/datos_prueba.dart';
import '../../../fakes/entorno_bd.dart';

class _RemotoFake implements RutaRemoteDataSource {
  Resultado<Ruta> respuesta = Exito(rutaPrueba());
  int llamadas = 0;

  @override
  Future<Resultado<Ruta>> calcular(SolicitudRuta solicitud) async {
    llamadas++;
    return respuesta;
  }
}

SolicitudRuta _solicitud({PerfilRuta perfil = PerfilRuta.aPie}) =>
    SolicitudRuta(
      usuarioId: 'u1',
      origen: const Coordenada(latitud: -0.22345, longitud: -78.51267),
      atractivoDestinoId: 'atractivo_uno',
      destino: const Coordenada(latitud: -0.2150, longitud: -78.5075),
      perfil: perfil,
    );

void main() {
  late EntornoBd entorno;
  late _RemotoFake remoto;
  late RutaRepositoryImpl repo;

  setUp(() async {
    entorno = await EntornoBd.crear();
    remoto = _RemotoFake();
    repo = RutaRepositoryImpl(remoto, entorno.rutas);
  });

  tearDown(() => entorno.cerrar());

  test('calcular guarda la ruta en caché con el origen redondeado', () async {
    final r = await repo.calcularRuta(_solicitud());

    expect(r, isA<Exito<Ruta>>());
    // La ruta devuelta conserva el origen exacto.
    expect((r as Exito<Ruta>).valor.origen.latitud, -0.22345);
    final fila = (await entorno.filas(TablaRutaCache.tabla)).single;
    expect(fila[TablaRutaCache.origenLatitud], -0.223);
    expect(fila[TablaRutaCache.origenLongitud], -78.513);
  });

  test(
    'obtenerUltimaRuta recupera la ruta con el destino del atractivo',
    () async {
      await repo.calcularRuta(_solicitud());

      final ruta = ((await repo.obtenerUltimaRuta(
        usuarioId: 'u1',
        atractivoId: 'atractivo_uno',
        perfil: PerfilRuta.aPie,
      )) as Exito<Ruta?>).valor!;

      expect(ruta.distanciaMetros, 1200);
      expect(ruta.destino, atractivoPrueba().ubicacion);
      // Corrección de expectativa M-3: el primer punto de la geometría era el
      // origen exacto; ahora se recorta (queda solo el destino).
      expect(ruta.geometria, hasLength(1));
      expect(ruta.geometria.last.latitud, -0.2150);
      expect(ruta.perfil, PerfilRuta.aPie);
    },
  );

  test(
    'la última ruta sustituye a la anterior (mismo destino y perfil)',
    () async {
      await repo.calcularRuta(_solicitud());
      remoto.respuesta = Exito(rutaPrueba(id: 'ruta2'));
      await repo.calcularRuta(_solicitud());

      final filas = await entorno.filas(TablaRutaCache.tabla);
      expect(filas.single[TablaRutaCache.id], 'ruta2');
    },
  );

  test('perfiles distintos conviven', () async {
    await repo.calcularRuta(_solicitud());
    remoto.respuesta = Exito(
      rutaPrueba(id: 'ruta2', perfil: PerfilRuta.enCoche),
    );
    await repo.calcularRuta(_solicitud(perfil: PerfilRuta.enCoche));
    expect(await entorno.filas(TablaRutaCache.tabla), hasLength(2));
  });

  test('M-3: geometria.first guardada no revela el origen exacto', () async {
    const origen = Coordenada(latitud: -0.22345, longitud: -78.51267);
    // ~11 m por cada 0,0001 grados de latitud.
    remoto.respuesta = Exito(
      Ruta(
        id: 'ruta_larga',
        usuarioId: 'u1',
        atractivoDestinoId: 'atractivo_uno',
        origen: origen,
        destino: const Coordenada(latitud: -0.2150, longitud: -78.5075),
        distanciaMetros: 1234,
        duracionSegundos: 900,
        perfil: PerfilRuta.aPie,
        geometria: const [
          origen,
          Coordenada(latitud: -0.22335, longitud: -78.51267), // ~11 m
          Coordenada(latitud: -0.22255, longitud: -78.51267), // ~100 m
          Coordenada(latitud: -0.22145, longitud: -78.51267), // ~210 m
          Coordenada(latitud: -0.2150, longitud: -78.5075),
        ],
        fechaCalculoUtc: kAhoraPrueba,
      ),
    );
    await repo.calcularRuta(_solicitud());

    final guardada = ((await repo.obtenerUltimaRuta(
      usuarioId: 'u1',
      atractivoId: 'atractivo_uno',
      perfil: PerfilRuta.aPie,
    )) as Exito<Ruta?>).valor!;

    expect(guardada.geometria, hasLength(2));
    expect(guardada.geometria.first.latitud, -0.22145);
    expect(guardada.geometria.contains(origen), isFalse);
  });

  test(
    'M-3: con todos los puntos cerca del origen se conserva el destino',
    () async {
      const origen = Coordenada(latitud: -0.22345, longitud: -78.51267);
      final fila = RutaModel.aMap(
        Ruta(
          id: 'r',
          atractivoDestinoId: 'atractivo_uno',
          origen: origen,
          destino: const Coordenada(latitud: -0.22340, longitud: -78.51267),
          distanciaMetros: 5,
          duracionSegundos: 4,
          perfil: PerfilRuta.aPie,
          geometria: const [
            origen,
            Coordenada(latitud: -0.22340, longitud: -78.51267),
          ],
          fechaCalculoUtc: kAhoraPrueba,
        ),
        usuarioId: 'u1',
      );

      final guardada = RutaModel.geometriaDeJson(
        fila[TablaRutaCache.geometria]! as String,
      );

      expect(guardada, [
        const Coordenada(latitud: -0.22340, longitud: -78.51267),
      ]);
    },
  );

  test('si el servicio falla, propaga el fallo y no toca la caché', () async {
    remoto.respuesta = const Fallo(SinConexionFailure());
    final r = await repo.calcularRuta(_solicitud());
    expect((r as Fallo).failure, isA<SinConexionFailure>());
    expect(await entorno.filas(TablaRutaCache.tabla), isEmpty);
  });

  test('si falla guardar la caché, igualmente devuelve la ruta', () async {
    remoto.respuesta = Exito(rutaPrueba(atractivoId: 'no_existe'));
    final r = await repo.calcularRuta(_solicitud());
    expect(r, isA<Exito<Ruta>>());
    expect(await entorno.filas(TablaRutaCache.tabla), isEmpty);
  });

  test('sin ruta guardada devuelve null', () async {
    final r = await repo.obtenerUltimaRuta(
      usuarioId: 'u1',
      atractivoId: 'atractivo_uno',
      perfil: PerfilRuta.aPie,
    );
    expect((r as Exito<Ruta?>).valor, isNull);
  });

  group('RutaModel', () {
    test('la geometría usa [longitud, latitud] y hace ida y vuelta', () {
      final puntos = [
        const Coordenada(latitud: -0.2, longitud: -78.5),
        const Coordenada(latitud: -0.3, longitud: -78.6),
      ];
      final json = RutaModel.geometriaAJson(puntos);
      expect(json, '[[-78.5,-0.2],[-78.6,-0.3]]');
      expect(RutaModel.geometriaDeJson(json).first.latitud, -0.2);
    });

    test('una geometría mal formada lanza FormatException', () {
      expect(() => RutaModel.geometriaDeJson('{}'), throwsFormatException);
      expect(() => RutaModel.geometriaDeJson('[[1]]'), throwsFormatException);
    });
  });
}
