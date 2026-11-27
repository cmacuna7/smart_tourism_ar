import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/entities/reconocimiento.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/usecases/confirmar_reconocimiento.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/usecases/reconocer_atractivo.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/value_objects/evaluacion_fotograma.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/value_objects/fotograma_imagen.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/value_objects/prediccion_imagen.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/value_objects/resultado_reconocimiento.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/value_objects/ventana_estabilidad.dart';

import '../../../fakes/datos_prueba.dart';
import '../../../fakes/generador_ids_secuencial.dart';
import '../../../fakes/mocks.dart';
import '../../../fakes/reconocedor_fake.dart';
import '../../../fakes/reloj_fijo.dart';

PrediccionImagen _alta(String etiqueta) => PrediccionImagen(
  etiqueta: etiqueta,
  confianza: 0.95,
  confianzaSegunda: 0.02,
);

void main() {
  late AuthRepositoryMock auth;
  late AtractivoRepositoryMock atractivos;
  late ReconocimientoRepositoryMock reconocimientos;

  setUpAll(registrarFallbacks);

  setUp(() {
    auth = AuthRepositoryMock();
    atractivos = AtractivoRepositoryMock();
    reconocimientos = ReconocimientoRepositoryMock();
    when(() => auth.usuarioActual).thenReturn(usuarioPrueba());
    when(() => atractivos.obtenerPorEtiqueta('atractivo_uno'))
        .thenAnswer((_) async => Exito(atractivoPrueba()));
    when(() => reconocimientos.registrar(any()))
        .thenAnswer((_) async => const Exito(null));
  });

  ReconocerAtractivo crear(ReconocedorFake reconocedor) => ReconocerAtractivo(
    reconocedor,
    ConfirmarReconocimiento(
      atractivos,
      reconocimientos,
      RelojFijo(),
      GeneradorIdsSecuencial('rec'),
    ),
    auth,
  );

  Future<Resultado<EvaluacionFotograma>> evaluar(
    ReconocerAtractivo caso, [
    VentanaEstabilidad ventana = const VentanaEstabilidad(),
  ]) => caso(fotograma: fotogramaPrueba(), ventana: ventana);

  test('sin sesión no clasifica y no está autorizado', () async {
    when(() => auth.usuarioActual).thenReturn(null);
    final resultado = await evaluar(crear(ReconocedorFake([])));
    expect((resultado as Fallo).failure, isA<NoAutorizadoFailure>());
  });

  test('propaga el fallo del reconocedor', () async {
    final resultado = await evaluar(crear(ReconocedorFake([])));
    expect((resultado as Fallo).failure, isA<ModeloNoDisponibleFailure>());
  });

  test(
    'un fotograma descartado devuelve NoReconocido y ventana vacía',
    () async {
      const baja = PrediccionImagen(
        etiqueta: 'atractivo_uno',
        confianza: 0.4,
        confianzaSegunda: 0.3,
      );
      final resultado = await evaluar(crear(ReconocedorFake([baja])));

      final evaluacion = (resultado as Exito<EvaluacionFotograma>).valor;
      expect(
        (evaluacion.resultado as NoReconocido).motivo,
        MotivoNoReconocido.bajoUmbral,
      );
      expect(evaluacion.ventana.consecutivos, 0);
      verifyNever(() => reconocimientos.registrar(any()));
    },
  );

  test('un candidato en curso conserva la ventana y no registra', () async {
    final resultado = await evaluar(
      crear(ReconocedorFake([_alta('atractivo_uno')])),
    );
    final evaluacion = (resultado as Exito<EvaluacionFotograma>).valor;
    final candidato = evaluacion.resultado as CandidatoEnCurso;
    expect(candidato.etiqueta, 'atractivo_uno');
    expect(candidato.consecutivos, 1);
    expect(evaluacion.ventana.consecutivos, 1);
    verifyNever(() => reconocimientos.registrar(any()));
  });

  test('tras 3 fotogramas estables confirma y registra una sola vez', () async {
    final caso = crear(
      ReconocedorFake([
        _alta('atractivo_uno'),
        _alta('atractivo_uno'),
        _alta('atractivo_uno'),
      ], versionModelo: '2.1.0'),
    );
    var ventana = const VentanaEstabilidad();
    late EvaluacionFotograma ultima;
    for (var i = 0; i < 3; i++) {
      ultima =
          ((await evaluar(caso, ventana)) as Exito<EvaluacionFotograma>).valor;
      ventana = ultima.ventana;
    }

    final reconocido = ultima.resultado as Reconocido;
    expect(reconocido.atractivo.id, 'atractivo_uno');
    expect(reconocido.reconocimiento.versionModelo, '2.1.0');
    expect(reconocido.reconocimiento.umbralAplicado, 0.80);
    expect(reconocido.reconocimiento.usuarioId, 'u1');
    expect(reconocido.reconocimiento.id, 'rec-1');
    expect(ultima.ventana.consecutivos, 0);
    final registrado =
        verify(() => reconocimientos.registrar(captureAny())).captured.single
            as Reconocimiento;
    expect(registrado.etiqueta, 'atractivo_uno');
    expect(registrado.confianza, 0.95);
  });

  test(
    'si la etiqueta no está en el catálogo, falla con NoEncontrado',
    () async {
      when(() => atractivos.obtenerPorEtiqueta(any()))
          .thenAnswer((_) async => const Fallo(NoEncontradoFailure()));
      final resultado = await evaluar(
        crear(ReconocedorFake([_alta('desconocida')])),
        const VentanaEstabilidad(etiqueta: 'desconocida', consecutivos: 2),
      );
      expect((resultado as Fallo).failure, isA<NoEncontradoFailure>());
    },
  );

  test('si falla al registrar, propaga el fallo', () async {
    when(() => reconocimientos.registrar(any()))
        .thenAnswer((_) async => const Fallo(AlmacenamientoFailure()));
    final resultado = await evaluar(
      crear(ReconocedorFake([_alta('atractivo_uno')])),
      const VentanaEstabilidad(etiqueta: 'atractivo_uno', consecutivos: 2),
    );
    expect((resultado as Fallo).failure, isA<AlmacenamientoFailure>());
  });

  group('entidades y value objects', () {
    test('Reconocimiento valida rangos y UTC', () {
      expect(
        () => Reconocimiento(
          id: 'r',
          usuarioId: 'u',
          atractivoId: 'a',
          etiqueta: 'e',
          confianza: 1.1,
          umbralAplicado: 0.8,
          versionModelo: '1',
          fechaUtc: DateTime.utc(2026),
        ),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => Reconocimiento(
          id: 'r',
          usuarioId: 'u',
          atractivoId: 'a',
          etiqueta: 'e',
          confianza: 0.5,
          umbralAplicado: 0.8,
          versionModelo: '1',
          fechaUtc: DateTime(2026),
        ),
        throwsA(isA<AssertionError>()),
      );
    });

    test('FotogramaImagen valida dimensiones y rotación', () {
      expect(
        () => FotogramaImagen(
          bytes: Uint8List(1),
          ancho: 0,
          alto: 1,
          formato: FormatoPixel.nv21,
          rotacionGrados: 0,
        ),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => FotogramaImagen(
          bytes: Uint8List(1),
          ancho: 1,
          alto: 1,
          formato: FormatoPixel.nv21,
          rotacionGrados: 45,
        ),
        throwsA(isA<AssertionError>()),
      );
    });
  });
}
