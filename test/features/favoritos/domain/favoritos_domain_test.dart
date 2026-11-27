import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/pagina.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/favoritos/domain/entities/favorito.dart';
import 'package:smart_tourism_ar/features/favoritos/domain/usecases/alternar_favorito.dart';
import 'package:smart_tourism_ar/features/favoritos/domain/usecases/listar_favoritos.dart';

import '../../../fakes/datos_prueba.dart';
import '../../../fakes/mocks.dart';
import '../../../fakes/reloj_fijo.dart';

void main() {
  late AuthRepositoryMock auth;
  late FavoritoRepositoryMock favoritos;

  setUpAll(registrarFallbacks);
  setUp(() {
    auth = AuthRepositoryMock();
    favoritos = FavoritoRepositoryMock();
    when(() => auth.usuarioActual).thenReturn(usuarioPrueba());
  });

  AlternarFavorito crear() => AlternarFavorito(auth, favoritos, RelojFijo());

  void esFavorito({required bool valor}) =>
      when(() => favoritos.esFavorito(usuarioId: 'u1', atractivoId: 'a1'))
          .thenAnswer((_) async => Exito(valor));

  group('AlternarFavorito', () {
    test('si no era favorito lo marca y devuelve true', () async {
      esFavorito(valor: false);
      when(() => favoritos.marcar(any()))
          .thenAnswer((_) async => const Exito(null));

      final resultado = await crear()('a1');

      expect((resultado as Exito<bool>).valor, isTrue);
      final marcado =
          verify(() => favoritos.marcar(captureAny())).captured.single
              as Favorito;
      expect(marcado.usuarioId, 'u1');
      expect(marcado.atractivoId, 'a1');
      expect(marcado.fechaUtc, kAhoraPrueba);
    });

    test('si era favorito lo desmarca y devuelve false', () async {
      esFavorito(valor: true);
      when(
        () => favoritos.desmarcar(
          usuarioId: 'u1',
          atractivoId: 'a1',
          fechaUtc: kAhoraPrueba,
        ),
      ).thenAnswer((_) async => const Exito(null));

      final resultado = await crear()('a1');

      expect((resultado as Exito<bool>).valor, isFalse);
      verifyNever(() => favoritos.marcar(any()));
    });

    test('sin sesión no está autorizado', () async {
      when(() => auth.usuarioActual).thenReturn(null);
      expect(
        ((await crear()('a1')) as Fallo).failure,
        isA<NoAutorizadoFailure>(),
      );
    });

    test('propaga el fallo al consultar o al escribir', () async {
      when(() => favoritos.esFavorito(usuarioId: 'u1', atractivoId: 'a1'))
          .thenAnswer((_) async => const Fallo(AlmacenamientoFailure()));
      expect(
        ((await crear()('a1')) as Fallo).failure,
        isA<AlmacenamientoFailure>(),
      );

      esFavorito(valor: false);
      when(() => favoritos.marcar(any()))
          .thenAnswer((_) async => const Fallo(DesconocidoFailure()));
      expect(
        ((await crear()('a1')) as Fallo).failure,
        isA<DesconocidoFailure>(),
      );
    });
  });

  group('ListarFavoritos', () {
    test('lista los favoritos del usuario actual', () async {
      when(
        () => favoritos.listar(usuarioId: 'u1'),
      ).thenAnswer((_) async => Exito(Pagina(elementos: [favoritoPrueba()])));
      final resultado = await ListarFavoritos(auth, favoritos)();
      expect(
        (resultado as Exito<Pagina<Favorito>>).valor.elementos,
        hasLength(1),
      );
    });

    test('sin sesión no está autorizado', () async {
      when(() => auth.usuarioActual).thenReturn(null);
      final resultado = await ListarFavoritos(auth, favoritos)();
      expect((resultado as Fallo).failure, isA<NoAutorizadoFailure>());
    });
  });

  test('Favorito valida ids y fecha UTC', () {
    expect(
      () => Favorito(
        usuarioId: '',
        atractivoId: 'a',
        fechaUtc: DateTime.utc(2026),
      ),
      throwsA(isA<AssertionError>()),
    );
    expect(
      () => Favorito(
        usuarioId: 'u',
        atractivoId: '',
        fechaUtc: DateTime.utc(2026),
      ),
      throwsA(isA<AssertionError>()),
    );
    expect(
      () =>
          Favorito(usuarioId: 'u', atractivoId: 'a', fechaUtc: DateTime(2026)),
      throwsA(isA<AssertionError>()),
    );
  });
}
