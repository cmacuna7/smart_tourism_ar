import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/coordenada.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/rutas/domain/entities/ruta.dart';
import 'package:smart_tourism_ar/features/rutas/domain/usecases/calcular_ruta_a_atractivo.dart';
import 'package:smart_tourism_ar/features/rutas/domain/value_objects/solicitud_ruta.dart';

import '../../../fakes/datos_prueba.dart';
import '../../../fakes/mocks.dart';
import '../../../fakes/sensor_ubicacion_fake.dart';

void main() {
  late AuthRepositoryMock auth;
  late AtractivoRepositoryMock atractivos;
  late RutaRepositoryMock rutas;
  late SensorUbicacionFake sensor;

  setUpAll(
    () => registerFallbackValue(
      const SolicitudRuta(
        usuarioId: 'u',
        origen: Coordenada(latitud: 0, longitud: 0),
        atractivoDestinoId: 'a',
        destino: Coordenada(latitud: 1, longitud: 1),
        perfil: PerfilRuta.aPie,
      ),
    ),
  );
  setUp(() {
    auth = AuthRepositoryMock();
    atractivos = AtractivoRepositoryMock();
    rutas = RutaRepositoryMock();
    sensor = SensorUbicacionFake(
      const Coordenada(latitud: -0.2234, longitud: -78.5126),
    );
    when(() => auth.usuarioActual).thenReturn(usuarioPrueba());
    when(() => atractivos.obtenerPorId('atractivo_uno'))
        .thenAnswer((_) async => Exito(atractivoPrueba()));
  });

  CalcularRutaAAtractivo crear() =>
      CalcularRutaAAtractivo(auth, sensor, atractivos, rutas);

  test('construye la solicitud con ubicación, destino y perfil', () async {
    when(() => rutas.calcularRuta(any()))
        .thenAnswer((_) async => Exito(rutaPrueba()));

    final resultado = await crear()(atractivoId: 'atractivo_uno');

    expect(resultado, isA<Exito<Ruta>>());
    final solicitud =
        verify(() => rutas.calcularRuta(captureAny())).captured.single
            as SolicitudRuta;
    expect(solicitud.usuarioId, 'u1');
    expect(solicitud.perfil, PerfilRuta.aPie);
    expect(solicitud.atractivoDestinoId, 'atractivo_uno');
    expect(solicitud.destino, atractivoPrueba().ubicacion);
    expect(solicitud.origen, sensor.ubicacion);
  });

  test('admite el perfil en coche', () async {
    when(() => rutas.calcularRuta(any()))
        .thenAnswer((_) async => Exito(rutaPrueba(perfil: PerfilRuta.enCoche)));
    await crear()(atractivoId: 'atractivo_uno', perfil: PerfilRuta.enCoche);
    final solicitud =
        verify(() => rutas.calcularRuta(captureAny())).captured.single
            as SolicitudRuta;
    expect(solicitud.perfil, PerfilRuta.enCoche);
  });

  test('sin sesión no está autorizado', () async {
    when(() => auth.usuarioActual).thenReturn(null);
    final resultado = await crear()(atractivoId: 'atractivo_uno');
    expect((resultado as Fallo).failure, isA<NoAutorizadoFailure>());
  });

  test('sin ubicación propaga UbicacionNoDisponible', () async {
    sensor.ubicacion = null;
    final resultado = await crear()(atractivoId: 'atractivo_uno');
    expect((resultado as Fallo).failure, isA<UbicacionNoDisponibleFailure>());
    verifyNever(() => rutas.calcularRuta(any()));
  });

  test('atractivo inexistente propaga NoEncontrado', () async {
    when(() => atractivos.obtenerPorId('x'))
        .thenAnswer((_) async => const Fallo(NoEncontradoFailure()));
    final resultado = await crear()(atractivoId: 'x');
    expect((resultado as Fallo).failure, isA<NoEncontradoFailure>());
  });

  test('origen igual al destino es una ValidacionFailure', () async {
    sensor.ubicacion = atractivoPrueba().ubicacion;
    final resultado = await crear()(atractivoId: 'atractivo_uno');
    expect((resultado as Fallo).failure, isA<ValidacionFailure>());
    verifyNever(() => rutas.calcularRuta(any()));
  });

  test('Ruta valida distancia, duración y fecha UTC', () {
    Ruta construir({int distancia = 1, int duracion = 1, DateTime? fecha}) =>
        Ruta(
          id: 'r',
          atractivoDestinoId: 'a',
          origen: const Coordenada(latitud: 0, longitud: 0),
          destino: const Coordenada(latitud: 1, longitud: 1),
          distanciaMetros: distancia,
          duracionSegundos: duracion,
          perfil: PerfilRuta.aPie,
          geometria: const [],
          fechaCalculoUtc: fecha ?? DateTime.utc(2026),
        );
    expect(construir, returnsNormally);
    expect(() => construir(distancia: -1), throwsA(isA<AssertionError>()));
    expect(() => construir(duracion: -1), throwsA(isA<AssertionError>()));
    expect(
      () => construir(fecha: DateTime(2026)),
      throwsA(isA<AssertionError>()),
    );
  });
}
