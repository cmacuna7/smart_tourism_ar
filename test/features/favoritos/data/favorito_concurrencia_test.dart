// Hallazgos H1 (última escritura entre dispositivos), H2 (alineación solo con
// la entrada vigente) y H3 (timeout de la transacción) de la fase 2.
import 'dart:async';
import 'dart:convert';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/core/data/cola/entrada_cola_model.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/tipo_entidad_sync.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/favoritos/data/datasources/remote/favorito_firestore_datasource.dart';
import 'package:smart_tourism_ar/features/favoritos/data/models/favorito_model.dart';
import 'package:smart_tourism_ar/features/sincronizacion/data/datasources/remote/despachador_firestore.dart';
import 'package:smart_tourism_ar/features/sincronizacion/data/politica_reintentos.dart';
import 'package:smart_tourism_ar/features/sincronizacion/data/sincronizador_pendientes.dart';

import '../../../fakes/datos_prueba.dart';
import '../../../fakes/entorno_bd.dart';
import '../../../fakes/firestore_lento.dart';
import '../../../fakes/reloj_fijo.dart';

const String _atractivo = 'atractivo_uno';

void main() {
  final base = kAhoraPrueba;
  final t1 = base.add(const Duration(minutes: 1));
  final t3 = base.add(const Duration(minutes: 3));
  final t4 = base.add(const Duration(minutes: 4));

  late FakeFirebaseFirestore firestore;
  late EntornoBd a;
  late EntornoBd b;

  SincronizadorPendientes sincronizador(
    EntornoBd entorno, {
    AlinearFavoritoLocal? alinear,
  }) => SincronizadorPendientes(
    entorno.cola,
    DespachadorFirestore({
      TipoEntidadSync.favorito: FavoritoFirestoreDataSource(
        firestore,
        alinear ?? entorno.favoritos.alinearDesdeServidor,
      ),
    }),
    PoliticaReintentos(),
    RelojFijo(base.add(const Duration(days: 1))),
  );

  Future<Map<String, dynamic>?> remoto() async =>
      (await firestore.doc('usuarios/u1/favoritos/$_atractivo').get()).data();

  Future<int> favoritosLocales(EntornoBd e) async =>
      (await e.filas(TablaFavorito.tabla)).length;

  setUp(() async {
    firestore = FakeFirebaseFirestore();
    a = await EntornoBd.crear();
    b = await EntornoBd.crear();
  });

  tearDown(() async {
    await a.cerrar();
    await b.cerrar();
  });

  group('H1: una baja antigua no borra un alta más nueva', () {
    test('A marca t1, desmarca t3 sin red; B marca t4; A sincroniza la baja '
        'y el favorito de B sobrevive', () async {
      final sincA = sincronizador(a);
      final sincB = sincronizador(b);
      await a.favoritos.marcar(favoritoPrueba(fecha: t1));
      await sincA.sincronizar('u1');
      expect((await remoto())!['fechaUtc'], isNotNull);

      await a.favoritos.desmarcar(
        usuarioId: 'u1',
        atractivoId: _atractivo,
        fechaUtc: t3,
      );
      await b.favoritos.marcar(favoritoPrueba(fecha: t4));
      await sincB.sincronizar('u1');
      await sincA.sincronizar('u1');

      final datos = await remoto();
      expect(datos, isNotNull, reason: 'la baja t3 no debe borrar el alta t4');
      expect(FavoritoModel.fechaDeDocumento(datos!), t4);
      expect(await favoritosLocales(a), 1);
      expect(await a.filas(TablaCola.tabla), isEmpty);
    });
  });

  group('H2: alinear solo si la entrada que lo originó sigue vigente', () {
    test('marcar y desmarcar durante el vuelo de la baja: el favorito no '
        'reaparece', () async {
      await firestore
          .doc('usuarios/u1/favoritos/$_atractivo')
          .set(FavoritoModel.aDocumento(favoritoPrueba(fecha: t4)));
      await a.favoritos.marcar(favoritoPrueba(fecha: t1));
      await a.favoritos.desmarcar(
        usuarioId: 'u1',
        atractivoId: _atractivo,
        fechaUtc: t3,
      );
      final compuerta = Completer<void>();
      final enAlinear = Completer<void>();
      final sinc = sincronizador(
        a,
        alinear: (remoto, id) async {
          enAlinear.complete();
          await compuerta.future;
          await a.favoritos.alinearDesdeServidor(remoto, id);
        },
      );

      final pasada = sinc.sincronizar('u1');
      await enAlinear.future;
      await a.favoritos.marcar(favoritoPrueba(fecha: t4));
      await a.favoritos.desmarcar(
        usuarioId: 'u1',
        atractivoId: _atractivo,
        fechaUtc: t4.add(const Duration(minutes: 1)),
      );
      compuerta.complete();
      await pasada;

      // Gana la última acción del usuario (desmarcar): ni reaparece en local
      // ni queda en el servidor tras procesar la baja nueva.
      expect(await favoritosLocales(a), 0);
      expect(await a.filas(TablaCola.tabla), isEmpty);
      expect(await remoto(), isNull);
    });

    test('sin interferencias la baja perdedora restituye el favorito y '
        'completa la entrada', () async {
      await firestore
          .doc('usuarios/u1/favoritos/$_atractivo')
          .set(FavoritoModel.aDocumento(favoritoPrueba(fecha: t4)));
      await a.favoritos.marcar(favoritoPrueba(fecha: t1));
      await a.favoritos.desmarcar(
        usuarioId: 'u1',
        atractivoId: _atractivo,
        fechaUtc: t3,
      );

      await sincronizador(a).sincronizar('u1');

      expect(await favoritosLocales(a), 1);
      expect(await a.filas(TablaCola.tabla), isEmpty);
    });

    test(
      'alinear con una entrada inexistente o no en proceso no inserta',
      () async {
        await a.favoritos.alinearDesdeServidor(favoritoPrueba(fecha: t4), 999);

        expect(await favoritosLocales(a), 0);
      },
    );

    test('un fallo local al alinear se reintenta: la entrada vuelve a '
        'pendiente con un intento', () async {
      await firestore
          .doc('usuarios/u1/favoritos/$_atractivo')
          .set(FavoritoModel.aDocumento(favoritoPrueba(fecha: t4)));
      await a.favoritos.marcar(favoritoPrueba(fecha: t1));
      await a.favoritos.desmarcar(
        usuarioId: 'u1',
        atractivoId: _atractivo,
        fechaUtc: t3,
      );
      final sinc = sincronizador(
        a,
        alinear: (_, _) async => throw StateError('bd'),
      );

      await sinc.sincronizar('u1');

      final cola = (await a.filas(TablaCola.tabla)).single;
      expect(cola[TablaCola.estado], 'pendiente');
      expect(cola[TablaCola.intentos], 1);
    });
  });

  group('H3: el timeout impide la escritura tardía', () {
    EntradaColaModel entrada() => EntradaColaModel(
      id: 1,
      usuarioId: 'u1',
      entidad: TipoEntidadSync.favorito,
      entidadId: _atractivo,
      operacion: OperacionSync.crear,
      payload: jsonEncode(FavoritoModel.aJson(favoritoPrueba(fecha: t1))),
      proximoIntentoUtc: t1,
      fechaCreacionUtc: t1,
    );

    testWidgets('si la lectura llega tras el timeout no se escribe', (
      tester,
    ) async {
      final tx = TransaccionLenta(const Duration(seconds: 15));
      final ds = FavoritoFirestoreDataSource(FirestoreLento(tx));
      Resultado<void>? resultado;
      unawaited(ds.enviar(entrada()).then((r) => resultado = r));

      await tester.pump(const Duration(seconds: 30));

      expect((resultado! as Fallo<void>).failure, isA<TiempoAgotadoFailure>());
      expect(tx.escrituras, isEmpty);
    });

    testWidgets('con la lectura a tiempo sí escribe', (tester) async {
      final tx = TransaccionLenta(const Duration(seconds: 1));
      final ds = FavoritoFirestoreDataSource(FirestoreLento(tx));
      Resultado<void>? resultado;
      unawaited(ds.enviar(entrada()).then((r) => resultado = r));

      await tester.pump(const Duration(seconds: 5));

      expect(resultado, isA<Exito<void>>());
      expect(tx.escrituras, ['set']);
    });
  });
}
