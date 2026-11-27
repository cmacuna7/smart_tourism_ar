import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/admin/domain/usecases/desactivar_atractivo.dart';
import 'package:smart_tourism_ar/features/admin/domain/usecases/guardar_atractivo.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/imagen_atractivo.dart';
import 'package:smart_tourism_ar/features/auth/domain/entities/usuario.dart';

import '../../../fakes/datos_prueba.dart';
import '../../../fakes/mocks.dart';

void main() {
  late AuthRepositoryMock auth;
  late AtractivoRepositoryMock atractivos;

  setUpAll(registrarFallbacks);
  setUp(() {
    auth = AuthRepositoryMock();
    atractivos = AtractivoRepositoryMock();
  });

  group('GuardarAtractivo', () {
    test('un administrador guarda el atractivo', () async {
      final atractivo = atractivoPrueba();
      when(() => auth.usuarioActual)
          .thenReturn(usuarioPrueba(rol: RolUsuario.administrador));
      when(() => atractivos.guardar(any()))
          .thenAnswer((_) async => Exito(atractivo));

      final resultado = await GuardarAtractivo(auth, atractivos)(atractivo);

      expect((resultado as Exito).valor, atractivo);
    });

    test('un turista o sin sesión no está autorizado', () async {
      when(() => auth.usuarioActual).thenReturn(usuarioPrueba());
      final turista = await GuardarAtractivo(auth, atractivos)(
        atractivoPrueba(),
      );
      when(() => auth.usuarioActual).thenReturn(null);
      final anonimo = await GuardarAtractivo(auth, atractivos)(
        atractivoPrueba(),
      );

      expect((turista as Fallo).failure, isA<NoAutorizadoFailure>());
      expect((anonimo as Fallo).failure, isA<NoAutorizadoFailure>());
      verifyNever(() => atractivos.guardar(any()));
    });
  });

  group('GuardarAtractivo valida sin depender de assert', () {
    setUp(() {
      when(() => auth.usuarioActual)
          .thenReturn(usuarioPrueba(rol: RolUsuario.administrador));
    });

    Future<Resultado<AtractivoTuristico>> guardar(AtractivoTuristico a) =>
        GuardarAtractivo(auth, atractivos)(a);

    test(
      'datos inválidos: ValidacionFailure con los campos, sin llamar',
      () async {
        // Pasan los `assert` de la entidad pero no la validación explícita.
        final resultado = await guardar(
          atractivoPrueba(
            nombre: '   ',
            imagenes: [
              ImagenAtractivo(orden: 0, rutaAsset: 'a'),
              ImagenAtractivo(orden: 0, rutaAsset: 'b'),
            ],
          ),
        );

        final failure = (resultado as Fallo).failure as ValidacionFailure;
        expect(failure.errores.keys, containsAll(['nombre', 'imagenes']));
        verifyNever(() => atractivos.guardar(any()));
      },
    );

    test('un rutaAsset vacío o una url sin host no se guardan', () async {
      for (final imagen in [
        ImagenAtractivo(orden: 0, rutaAsset: ''),
        ImagenAtractivo(orden: 0, url: 'https://'),
      ]) {
        final resultado = await guardar(atractivoPrueba(imagenes: [imagen]));
        expect((resultado as Fallo).failure, isA<ValidacionFailure>());
      }
      verifyNever(() => atractivos.guardar(any()));
    });

    test('un turista recibe NoAutorizado antes que la validación', () async {
      when(() => auth.usuarioActual).thenReturn(usuarioPrueba());
      final resultado = await guardar(atractivoPrueba(nombre: '  '));
      expect((resultado as Fallo).failure, isA<NoAutorizadoFailure>());
    });
  });

  group('DesactivarAtractivo', () {
    test('un administrador desactiva con la versión esperada', () async {
      when(() => auth.usuarioActual)
          .thenReturn(usuarioPrueba(rol: RolUsuario.administrador));
      when(() => atractivos.desactivar(id: 'a', versionEsperada: 3))
          .thenAnswer((_) async => const Exito(null));

      final resultado = await DesactivarAtractivo(auth, atractivos)(
        id: 'a',
        versionEsperada: 3,
      );

      expect(resultado, isA<Exito<void>>());
    });

    test('un turista no está autorizado', () async {
      when(() => auth.usuarioActual).thenReturn(usuarioPrueba());
      final resultado = await DesactivarAtractivo(auth, atractivos)(
        id: 'a',
        versionEsperada: 1,
      );
      expect((resultado as Fallo).failure, isA<NoAutorizadoFailure>());
    });
  });
}
