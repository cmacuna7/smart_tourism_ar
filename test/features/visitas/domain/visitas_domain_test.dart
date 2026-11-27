import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/pagina.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/visitas/domain/entities/visita.dart';
import 'package:smart_tourism_ar/features/visitas/domain/usecases/listar_visitas.dart';
import 'package:smart_tourism_ar/features/visitas/domain/usecases/registrar_visita.dart';
import 'package:smart_tourism_ar/features/visitas/domain/value_objects/resultado_registro_visita.dart';

import '../../../fakes/datos_prueba.dart';
import '../../../fakes/generador_ids_secuencial.dart';
import '../../../fakes/mocks.dart';
import '../../../fakes/reloj_fijo.dart';

void main() {
  late AuthRepositoryMock auth;
  late VisitaRepositoryMock visitas;
  late RelojFijo reloj;

  setUpAll(registrarFallbacks);
  setUp(() {
    auth = AuthRepositoryMock();
    visitas = VisitaRepositoryMock();
    reloj = RelojFijo();
    when(() => auth.usuarioActual).thenReturn(usuarioPrueba());
  });

  RegistrarVisita crear() =>
      RegistrarVisita(auth, visitas, reloj, GeneradorIdsSecuencial('vis'));

  group('RegistrarVisita', () {
    test('sin sesión no está autorizado', () async {
      when(() => auth.usuarioActual).thenReturn(null);
      final resultado = await crear()(atractivoId: 'a');
      expect((resultado as Fallo).failure, isA<NoAutorizadoFailure>());
    });

    test('inserta con ventana de 24 h y origen manual', () async {
      when(
        () => visitas.registrar(
          any(),
          ventanaDesdeUtc: any(named: 'ventanaDesdeUtc'),
        ),
      ).thenAnswer((_) async => const Exito(true));

      final resultado = await crear()(atractivoId: 'a1');

      final registrada = (resultado as Exito<ResultadoRegistroVisita>).valor;
      expect(registrada, isA<VisitaRegistrada>());
      expect(registrada.visita.id, 'vis-1');
      expect(registrada.visita.origen, OrigenVisita.manual);
      expect(registrada.visita.fechaUtc, reloj.ahoraUtc());
      final capturado =
          verify(
                () => visitas.registrar(
                  any(),
                  ventanaDesdeUtc: captureAny(named: 'ventanaDesdeUtc'),
                ),
              ).captured.single
              as DateTime;
      expect(capturado, reloj.ahoraUtc().subtract(kVentanaVisitaDuplicada));
    });

    test('con reconocimientoId el origen es reconocimiento', () async {
      when(
        () => visitas.registrar(
          any(),
          ventanaDesdeUtc: any(named: 'ventanaDesdeUtc'),
        ),
      ).thenAnswer((_) async => const Exito(true));

      final resultado = await crear()(
        atractivoId: 'a1',
        reconocimientoId: 'r9',
      );

      final visita = (resultado as Exito<ResultadoRegistroVisita>).valor.visita;
      expect(visita.origen, OrigenVisita.reconocimiento);
      expect(visita.reconocimientoId, 'r9');
    });

    test('si ya había una en la ventana devuelve la previa', () async {
      final previa = visitaPrueba(id: 'previa');
      when(
        () => visitas.registrar(
          any(),
          ventanaDesdeUtc: any(named: 'ventanaDesdeUtc'),
        ),
      ).thenAnswer((_) async => const Exito(false));
      when(() => visitas.obtenerUltima(usuarioId: 'u1', atractivoId: 'a1'))
          .thenAnswer((_) async => Exito(previa));

      final resultado = await crear()(atractivoId: 'a1');

      final valor = (resultado as Exito<ResultadoRegistroVisita>).valor;
      expect(valor, isA<YaRegistradaRecientemente>());
      expect(valor.visita.id, 'previa');
    });

    test('si no encuentra la previa tras un false, falla', () async {
      when(
        () => visitas.registrar(
          any(),
          ventanaDesdeUtc: any(named: 'ventanaDesdeUtc'),
        ),
      ).thenAnswer((_) async => const Exito(false));
      when(() => visitas.obtenerUltima(usuarioId: 'u1', atractivoId: 'a1'))
          .thenAnswer((_) async => const Exito(null));
      final resultado = await crear()(atractivoId: 'a1');
      expect((resultado as Fallo).failure, isA<DesconocidoFailure>());
    });

    test('propaga fallos del repositorio', () async {
      when(
        () => visitas.registrar(
          any(),
          ventanaDesdeUtc: any(named: 'ventanaDesdeUtc'),
        ),
      ).thenAnswer((_) async => const Fallo(AlmacenamientoFailure()));
      expect(
        ((await crear()(atractivoId: 'a1')) as Fallo).failure,
        isA<AlmacenamientoFailure>(),
      );

      when(
        () => visitas.registrar(
          any(),
          ventanaDesdeUtc: any(named: 'ventanaDesdeUtc'),
        ),
      ).thenAnswer((_) async => const Exito(false));
      when(() => visitas.obtenerUltima(usuarioId: 'u1', atractivoId: 'a1'))
          .thenAnswer((_) async => const Fallo(AlmacenamientoFailure()));
      expect(
        ((await crear()(atractivoId: 'a1')) as Fallo).failure,
        isA<AlmacenamientoFailure>(),
      );
    });
  });

  group('ListarVisitas', () {
    test('lista las visitas del usuario actual con cursor y límite', () async {
      when(() => visitas.listar(usuarioId: 'u1', cursor: 'c', limite: 5))
          .thenAnswer((_) async => Exito(Pagina(elementos: [visitaPrueba()])));

      final resultado = await ListarVisitas(auth, visitas)(
        cursor: 'c',
        limite: 5,
      );

      expect(
        (resultado as Exito<Pagina<Visita>>).valor.elementos,
        hasLength(1),
      );
    });

    test('sin sesión no está autorizado', () async {
      when(() => auth.usuarioActual).thenReturn(null);
      final resultado = await ListarVisitas(auth, visitas)();
      expect((resultado as Fallo).failure, isA<NoAutorizadoFailure>());
    });
  });

  test('Visita valida id y fecha UTC', () {
    expect(
      () => Visita(
        id: '',
        usuarioId: 'u',
        atractivoId: 'a',
        fechaUtc: DateTime.utc(2026),
        origen: OrigenVisita.manual,
      ),
      throwsA(isA<AssertionError>()),
    );
    expect(
      () => Visita(
        id: 'v',
        usuarioId: 'u',
        atractivoId: 'a',
        fechaUtc: DateTime(2026),
        origen: OrigenVisita.manual,
      ),
      throwsA(isA<AssertionError>()),
    );
  });
}
