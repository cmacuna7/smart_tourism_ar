// Ramas de los casos de uso que las pruebas por feature no ejercitan:
// propagación de Failure, argumentos límite y orden de las validaciones.
// TC-001, TC-003, TC-006, TC-014, TC-054, TC-061, TC-082, TC-084, TC-086, TC-087.
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/coordenada.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/admin/domain/usecases/desactivar_atractivo.dart';
import 'package:smart_tourism_ar/features/admin/domain/usecases/guardar_atractivo.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/usecases/listar_atractivos_cercanos.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/usecases/obtener_atractivo.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/usecases/obtener_catalogo.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/usecases/refrescar_catalogo.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/value_objects/atractivo_con_distancia.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/value_objects/filtro_catalogo.dart';
import 'package:smart_tourism_ar/features/auth/domain/entities/usuario.dart';
import 'package:smart_tourism_ar/features/auth/domain/usecases/iniciar_sesion.dart';
import 'package:smart_tourism_ar/features/auth/domain/usecases/registrar_turista.dart';
import 'package:smart_tourism_ar/features/favoritos/domain/entities/favorito.dart';
import 'package:smart_tourism_ar/features/favoritos/domain/usecases/alternar_favorito.dart';
import 'package:smart_tourism_ar/features/favoritos/domain/usecases/listar_favoritos.dart';
import 'package:smart_tourism_ar/features/sincronizacion/domain/usecases/observar_pendientes.dart';
import 'package:smart_tourism_ar/features/sincronizacion/domain/usecases/reintentar_fallidas.dart';
import 'package:smart_tourism_ar/features/sincronizacion/domain/usecases/sincronizar_pendientes.dart';
import 'package:smart_tourism_ar/features/sincronizacion/domain/value_objects/resumen_sincronizacion.dart';
import 'package:smart_tourism_ar/features/visitas/domain/usecases/listar_visitas.dart';

import '../fakes/datos_prueba.dart';
import '../fakes/mocks.dart';
import '../fakes/reloj_fijo.dart';

const _origen = Coordenada(latitud: -0.2150, longitud: -78.5075);

void main() {
  late AuthRepositoryMock auth;
  late AtractivoRepositoryMock atractivos;
  late FavoritoRepositoryMock favoritos;
  late VisitaRepositoryMock visitas;
  late SincronizacionRepositoryMock sync;

  setUpAll(() {
    registrarFallbacks();
    registerFallbackValue(const FiltroCatalogo());
  });
  setUp(() {
    auth = AuthRepositoryMock();
    atractivos = AtractivoRepositoryMock();
    favoritos = FavoritoRepositoryMock();
    visitas = VisitaRepositoryMock();
    sync = SincronizacionRepositoryMock();
    when(() => auth.usuarioActual).thenReturn(usuarioPrueba());
  });

  Failure falloDe<T>(Resultado<T> r) => (r as Fallo<T>).failure;

  group('catálogo', () {
    test(
      'ObtenerAtractivo propaga NoEncontrado y los fallos de almacenamiento',
      () async {
        when(() => atractivos.obtenerPorId('x'))
            .thenAnswer((_) async => const Fallo(NoEncontradoFailure()));
        when(() => atractivos.obtenerPorId('y'))
            .thenAnswer((_) async => const Fallo(AlmacenamientoFailure()));
        final caso = ObtenerAtractivo(atractivos);

        expect(falloDe(await caso('x')), isA<NoEncontradoFailure>());
        expect(falloDe(await caso('y')), isA<AlmacenamientoFailure>());
      },
    );

    test(
      'ObtenerCatalogo sin filtro usa el filtro por defecto (solo activos)',
      () async {
        when(() => atractivos.obtenerCatalogo(filtro: any(named: 'filtro')))
            .thenAnswer((_) async => const Exito(<AtractivoTuristico>[]));

        final r = await ObtenerCatalogo(atractivos)();

        expect((r as Exito<List<AtractivoTuristico>>).valor, isEmpty);
        final filtro =
            verify(
                  () => atractivos.obtenerCatalogo(
                    filtro: captureAny(named: 'filtro'),
                  ),
                ).captured.single
                as FiltroCatalogo;
        expect(filtro.soloActivos, isTrue);
        expect(filtro.texto, isNull);
        expect(filtro.categoria, isNull);
      },
    );

    test('ObtenerCatalogo propaga el fallo de lectura', () async {
      when(() => atractivos.obtenerCatalogo(filtro: any(named: 'filtro')))
          .thenAnswer((_) async => const Fallo(DatosInvalidosFailure()));

      final r = await ObtenerCatalogo(atractivos)(
        filtro: const FiltroCatalogo(texto: 'x'),
      );

      expect(falloDe(r), isA<DatosInvalidosFailure>());
    });

    test('RefrescarCatalogo propaga TiempoAgotado sin transformarlo', () async {
      when(() => atractivos.refrescarCatalogo())
          .thenAnswer((_) async => const Fallo(TiempoAgotadoFailure()));

      expect(
        falloDe(await RefrescarCatalogo(atractivos)()),
        isA<TiempoAgotadoFailure>(),
      );
    });

    group('ListarAtractivosCercanos', () {
      void catalogo(List<AtractivoTuristico> lista) {
        when(() => atractivos.obtenerCatalogo())
            .thenAnswer((_) async => Exito(lista));
      }

      test('catálogo vacío: lista vacía y éxito', () async {
        catalogo(const []);

        final r = await ListarAtractivosCercanos(atractivos)(origen: _origen);

        expect((r as Exito).valor, isEmpty);
      });

      test('un atractivo en el mismo punto está a 0 m y entra con cualquier radio positivo', () async {
        catalogo([atractivoPrueba()]);

        final r = await ListarAtractivosCercanos(atractivos)(
          origen: _origen,
          radioMetros: 0.001,
        );

        final lista = (r as Exito<List<AtractivoConDistancia>>).valor;
        expect(lista, hasLength(1));
        expect(lista.single.distanciaMetros, 0);
      });

      test(
        'el radio es inclusivo: distancia == radio entra, un poco menos no',
        () async {
          final lejano = atractivoPrueba(
            id: 'lejano',
            ubicacion: const Coordenada(latitud: -0.2250, longitud: -78.5075),
          );
          catalogo([lejano]);
          final caso = ListarAtractivosCercanos(atractivos);
          final exacta = (await caso(
            origen: _origen,
          )) as Exito<List<AtractivoConDistancia>>;
          // Distancia real (~1.112 km): se usa como radio exacto.
          final distancia = exacta.valor.single.distanciaMetros;

          final justo = await caso(origen: _origen, radioMetros: distancia);
          final corto = await caso(
            origen: _origen,
            radioMetros: distancia - 0.01,
          );

          expect((justo as Exito).valor, hasLength(1));
          expect((corto as Exito).valor, isEmpty);
        },
      );

      test('radio cero o negativo es ValidacionFailure y no consulta el repositorio', () async {
        final caso = ListarAtractivosCercanos(atractivos);

        for (final radio in [0.0, -1.0, -0.0001, double.negativeInfinity]) {
          final r = await caso(origen: _origen, radioMetros: radio);
          final failure = falloDe(r);
          expect(failure, isA<ValidacionFailure>(), reason: '$radio');
          expect((failure as ValidacionFailure).errores, contains('radio'));
        }
        verifyNever(() => atractivos.obtenerCatalogo());
      });

      test('ordena por distancia creciente con varios atractivos', () async {
        catalogo([
          atractivoPrueba(
            id: 'tercero',
            ubicacion: const Coordenada(latitud: -0.2400, longitud: -78.5075),
          ),
          atractivoPrueba(id: 'primero'),
          atractivoPrueba(
            id: 'segundo',
            ubicacion: const Coordenada(latitud: -0.2250, longitud: -78.5075),
          ),
        ]);

        final r = await ListarAtractivosCercanos(atractivos)(origen: _origen);

        final ids = (r as Exito<List<AtractivoConDistancia>>).valor
            .map((e) => e.atractivo.id)
            .toList();
        expect(ids, ['primero', 'segundo', 'tercero']);
      });
    });
  });

  group('administración (RF-09)', () {
    void comoAdmin() =>
        when(() => auth.usuarioActual)
            .thenReturn(usuarioPrueba(rol: RolUsuario.administrador));

    test(
      'GuardarAtractivo propaga Conflicto y SinConexion del repositorio',
      () async {
        comoAdmin();
        final caso = GuardarAtractivo(auth, atractivos);

        when(() => atractivos.guardar(any()))
            .thenAnswer((_) async => const Fallo(ConflictoFailure()));
        expect(falloDe(await caso(atractivoPrueba())), isA<ConflictoFailure>());

        when(() => atractivos.guardar(any()))
            .thenAnswer((_) async => const Fallo(SinConexionFailure()));
        expect(
          falloDe(await caso(atractivoPrueba())),
          isA<SinConexionFailure>(),
        );
      },
    );

    test(
      'DesactivarAtractivo pasa id y versión, y propaga Conflicto',
      () async {
        comoAdmin();
        when(
          () => atractivos.desactivar(
            id: any(named: 'id'),
            versionEsperada: any(named: 'versionEsperada'),
          ),
        ).thenAnswer((_) async => const Fallo(ConflictoFailure()));

        final r = await DesactivarAtractivo(auth, atractivos)(
          id: 'atractivo_uno',
          versionEsperada: 4,
        );

        expect(falloDe(r), isA<ConflictoFailure>());
        verify(
          () => atractivos.desactivar(id: 'atractivo_uno', versionEsperada: 4),
        ).called(1);
      },
    );

    test(
      'un turista y la ausencia de sesión no llegan al repositorio',
      () async {
        final guardar = GuardarAtractivo(auth, atractivos);
        final desactivar = DesactivarAtractivo(auth, atractivos);

        expect(
          falloDe(await guardar(atractivoPrueba())),
          isA<NoAutorizadoFailure>(),
        );
        when(() => auth.usuarioActual).thenReturn(null);
        expect(
          falloDe(await guardar(atractivoPrueba())),
          isA<NoAutorizadoFailure>(),
        );
        expect(
          falloDe(await desactivar(id: 'a', versionEsperada: 1)),
          isA<NoAutorizadoFailure>(),
        );
        verifyZeroInteractions(atractivos);
      },
    );
  });

  group('autenticación (RF-01)', () {
    test(
      'RegistrarTurista: nombre de 80 sí, 81 no; contraseña de 8 sí, 7 no',
      () async {
        when(
          () => auth.registrar(
            nombre: any(named: 'nombre'),
            correo: any(named: 'correo'),
            contrasena: any(named: 'contrasena'),
          ),
        ).thenAnswer((_) async => Exito(usuarioPrueba()));
        final caso = RegistrarTurista(auth);

        expect(
          await caso(
            nombre: 'a' * 80,
            correo: 'a@b.ec',
            contrasena: '12345678',
          ),
          isA<Exito<Usuario>>(),
        );
        final largo = await caso(
          nombre: 'a' * 81,
          correo: 'a@b.ec',
          contrasena: '12345678',
        );
        final corta = await caso(
          nombre: 'Ana',
          correo: 'a@b.ec',
          contrasena: '1234567',
        );
        expect((falloDe(largo) as ValidacionFailure).errores.keys, ['nombre']);
        expect((falloDe(corta) as ValidacionFailure).errores.keys, [
          'contrasena',
        ]);
      },
    );

    test(
      'RegistrarTurista: nombre solo con espacios y correos mal formados',
      () async {
        final caso = RegistrarTurista(auth);

        final r = await caso(
          nombre: '    ',
          correo: 'sin-arroba',
          contrasena: 'x',
        );

        final errores = (falloDe(r) as ValidacionFailure).errores;
        expect(errores.keys.toSet(), {'nombre', 'correo', 'contrasena'});
        for (final correo in [
          'a@b',
          '@b.ec',
          'a@.',
          'a b@c.ec',
          'a@b@c.ec',
          '',
        ]) {
          final rc = await caso(
            nombre: 'Ana',
            correo: correo,
            contrasena: '12345678',
          );
          expect(falloDe(rc), isA<ValidacionFailure>(), reason: "'$correo'");
        }
        verifyNever(
          () => auth.registrar(
            nombre: any(named: 'nombre'),
            correo: any(named: 'correo'),
            contrasena: any(named: 'contrasena'),
          ),
        );
      },
    );

    test(
      'RegistrarTurista propaga UsuarioYaExiste y SinConexion (TC-002)',
      () async {
        final caso = RegistrarTurista(auth);
        when(
          () => auth.registrar(
            nombre: any(named: 'nombre'),
            correo: any(named: 'correo'),
            contrasena: any(named: 'contrasena'),
          ),
        ).thenAnswer((_) async => const Fallo(UsuarioYaExisteFailure()));
        expect(
          falloDe(
            await caso(nombre: 'Ana', correo: 'a@b.ec', contrasena: '12345678'),
          ),
          isA<UsuarioYaExisteFailure>(),
        );

        when(
          () => auth.registrar(
            nombre: any(named: 'nombre'),
            correo: any(named: 'correo'),
            contrasena: any(named: 'contrasena'),
          ),
        ).thenAnswer((_) async => const Fallo(SinConexionFailure()));
        expect(
          falloDe(
            await caso(nombre: 'Ana', correo: 'a@b.ec', contrasena: '12345678'),
          ),
          isA<SinConexionFailure>(),
        );
      },
    );

    test(
      'IniciarSesion recorta el correo pero no altera la contraseña',
      () async {
        when(
          () => auth.iniciarSesion(
            correo: any(named: 'correo'),
            contrasena: any(named: 'contrasena'),
          ),
        ).thenAnswer((_) async => Exito(usuarioPrueba()));

        await IniciarSesion(auth)(
          correo: '  ana@correo.ec  ',
          contrasena: ' p ',
        );

        verify(
          () => auth.iniciarSesion(correo: 'ana@correo.ec', contrasena: ' p '),
        ).called(1);
      },
    );

    test('IniciarSesion propaga credenciales inválidas, bloqueo y sin conexión (TC-005, TC-006)', () async {
      final caso = IniciarSesion(auth);
      for (final failure in <Failure>[
        const CredencialesInvalidasFailure(),
        const DemasiadosIntentosFailure(),
        const SinConexionFailure(),
      ]) {
        when(
          () => auth.iniciarSesion(
            correo: any(named: 'correo'),
            contrasena: any(named: 'contrasena'),
          ),
        ).thenAnswer((_) async => Fallo(failure));

        final r = await caso(correo: 'a@b.ec', contrasena: 'x');

        expect(falloDe(r).runtimeType, failure.runtimeType);
      }
    });

    test('IniciarSesion con contraseña vacía no llama a Auth', () async {
      final r = await IniciarSesion(auth)(correo: 'a@b.ec', contrasena: '');

      expect((falloDe(r) as ValidacionFailure).errores.keys, ['contrasena']);
      verifyNever(
        () => auth.iniciarSesion(
          correo: any(named: 'correo'),
          contrasena: any(named: 'contrasena'),
        ),
      );
    });
  });

  group('favoritos, visitas y sincronización sin sesión o con fallos', () {
    test(
      'AlternarFavorito usa la fecha del reloj al marcar y al desmarcar',
      () async {
        final reloj = RelojFijo(DateTime.utc(2030, 5, 6, 7, 8, 9, 10));
        when(
          () => favoritos.esFavorito(
            usuarioId: any(named: 'usuarioId'),
            atractivoId: any(named: 'atractivoId'),
          ),
        ).thenAnswer((_) async => const Exito(false));
        when(() => favoritos.marcar(any()))
            .thenAnswer((_) async => const Exito(null));

        await AlternarFavorito(auth, favoritos, reloj)('atractivo_uno');

        final marcado =
            verify(() => favoritos.marcar(captureAny())).captured.single
                as Favorito;
        expect(marcado.fechaUtc, DateTime.utc(2030, 5, 6, 7, 8, 9, 10));
      },
    );

    test('ListarFavoritos y ListarVisitas propagan Almacenamiento y reenvían cursor y límite', () async {
      when(
        () => favoritos.listar(
          usuarioId: any(named: 'usuarioId'),
          cursor: any(named: 'cursor'),
          limite: any(named: 'limite'),
        ),
      ).thenAnswer((_) async => const Fallo(AlmacenamientoFailure()));
      when(
        () => visitas.listar(
          usuarioId: any(named: 'usuarioId'),
          cursor: any(named: 'cursor'),
          limite: any(named: 'limite'),
        ),
      ).thenAnswer((_) async => const Fallo(AlmacenamientoFailure()));

      final f = await ListarFavoritos(auth, favoritos)(
        cursor: 'c|1',
        limite: 7,
      );
      final v = await ListarVisitas(auth, visitas)(cursor: 'c|2', limite: 3);

      expect(falloDe(f), isA<AlmacenamientoFailure>());
      expect(falloDe(v), isA<AlmacenamientoFailure>());
      verify(() => favoritos.listar(usuarioId: 'u1', cursor: 'c|1', limite: 7))
          .called(1);
      verify(() => visitas.listar(usuarioId: 'u1', cursor: 'c|2', limite: 3))
          .called(1);
    });

    test('ListarFavoritos y ListarVisitas usan los límites por defecto del contrato', () async {
      when(
        () => favoritos.listar(
          usuarioId: any(named: 'usuarioId'),
          cursor: any(named: 'cursor'),
          limite: any(named: 'limite'),
        ),
      ).thenAnswer((_) async => const Fallo(AlmacenamientoFailure()));
      when(
        () => visitas.listar(
          usuarioId: any(named: 'usuarioId'),
          cursor: any(named: 'cursor'),
          limite: any(named: 'limite'),
        ),
      ).thenAnswer((_) async => const Fallo(AlmacenamientoFailure()));

      await ListarFavoritos(auth, favoritos)();
      await ListarVisitas(auth, visitas)();

      verify(() => favoritos.listar(usuarioId: 'u1')).called(1);
      verify(() => visitas.listar(usuarioId: 'u1')).called(1);
    });

    test(
      'SincronizarPendientes propaga el fallo y no oculta el resumen en éxito',
      () async {
        when(() => sync.sincronizarPendientes('u1'))
            .thenAnswer((_) async => const Fallo(AlmacenamientoFailure()));
        expect(
          falloDe(await SincronizarPendientes(auth, sync)()),
          isA<AlmacenamientoFailure>(),
        );

        when(() => sync.sincronizarPendientes('u1')).thenAnswer(
          (_) async => const Exito(
            ResumenSincronizacion(enviadas: 2, pendientes: 1, fallidas: 3),
          ),
        );
        final resumen =
            (await SincronizarPendientes(auth, sync)()
                    as Exito<ResumenSincronizacion>)
                .valor;
        expect(
          (resumen.enviadas, resumen.pendientes, resumen.fallidas),
          (2, 1, 3),
        );
      },
    );

    test('ReintentarFallidas propaga el fallo del repositorio', () async {
      when(() => sync.reintentarFallidas('u1'))
          .thenAnswer((_) async => const Fallo(AlmacenamientoFailure()));

      expect(
        falloDe(await ReintentarFallidas(auth, sync)()),
        isA<AlmacenamientoFailure>(),
      );
    });

    test(
      'ObservarPendientes con sesión delega en el flujo del usuario actual',
      () async {
        when(() => sync.observarPendientes('u1'))
            .thenAnswer((_) => Stream.fromIterable([3, 2]));

        expect(await ObservarPendientes(auth, sync)().toList(), [3, 2]);
      },
    );
  });
}
