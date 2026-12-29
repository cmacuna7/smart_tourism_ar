import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/atractivos/data/datasources/local/metadatos_sync_local_datasource.dart';
import 'package:smart_tourism_ar/features/atractivos/data/datasources/remote/atractivo_remote_datasource.dart';
import 'package:smart_tourism_ar/features/atractivos/data/repositories/atractivo_repository_impl.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/value_objects/archivo_subida.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/value_objects/filtro_catalogo.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/value_objects/resumen_refresco.dart';

import '../../../fakes/datos_prueba.dart';
import '../../../fakes/entorno_bd.dart';
import '../../../fakes/reloj_fijo.dart';

/// Servidor simulado: ordena por fecha e id y respeta `desdeUtc` y la
/// paginación por `despuesDeId`.
class _RemotoFake implements AtractivoRemoteDataSource {
  List<AtractivoTuristico> documentos = [];
  Failure? fallo;
  final List<DateTime?> desdeRecibidos = [];

  @override
  Future<Resultado<List<AtractivoTuristico>>> obtenerLote({
    DateTime? desdeUtc,
    CursorCatalogo? despuesDe,
    int limite = kTamanoLoteCatalogo,
  }) async {
    desdeRecibidos.add(desdeUtc);
    if (fallo != null) return Fallo(fallo!);
    final ordenados = [...documentos]
      ..sort((a, b) {
        final porFecha = a.fechaActualizacionUtc.compareTo(
          b.fechaActualizacionUtc,
        );
        return porFecha != 0 ? porFecha : a.id.compareTo(b.id);
      });
    final filtrados = ordenados.where(
      (d) => desdeUtc == null || !d.fechaActualizacionUtc.isBefore(desdeUtc),
    );
    var lista = filtrados.toList();
    if (despuesDe != null) {
      final indice = lista.indexWhere((d) => d.id == despuesDe.id);
      lista = lista.sublist(indice + 1);
    }
    return Exito(lista.take(limite).toList());
  }

  @override
  Future<Resultado<AtractivoTuristico>> guardar(AtractivoTuristico a) async {
    if (fallo != null) return Fallo(fallo!);
    return Exito(a);
  }

  @override
  Future<Resultado<AtractivoTuristico>> desactivar({
    required String id,
    required int versionEsperada,
  }) async {
    if (fallo != null) return Fallo(fallo!);
    return Exito(
      atractivoPrueba(id: id, version: versionEsperada + 1, activo: false),
    );
  }
}

void main() {
  late EntornoBd entorno;
  late _RemotoFake remoto;
  late AtractivoRepositoryImpl repo;

  setUp(() async {
    entorno = await EntornoBd.crear(atractivos: []);
    remoto = _RemotoFake();
    repo = AtractivoRepositoryImpl(
      entorno.atractivos,
      entorno.metadatos,
      remoto,
      RelojFijo(),
    );
  });

  tearDown(() => entorno.cerrar());

  ResumenRefresco resumen(Resultado<ResumenRefresco> r) =>
      (r as Exito<ResumenRefresco>).valor;

  List<AtractivoTuristico> generar(int cantidad, {int version = 1}) => [
    for (var i = 0; i < cantidad; i++)
      atractivoPrueba(
        id: 'atractivo_${i.toString().padLeft(3, '0')}',
        nombre: 'Atractivo $i',
        version: version,
        fecha: DateTime.utc(2026, 11).add(Duration(seconds: i)),
      ),
  ];

  test('el refresco inicial trae todo y avanza el cursor', () async {
    remoto.documentos = generar(3);

    final r = resumen(await repo.refrescarCatalogo());

    expect(r.nuevos, 3);
    expect(
      await entorno.metadatos.leerFecha(kClaveCursorCatalogo),
      DateTime.utc(2026, 11, 1, 0, 0, 2),
    );
    expect(remoto.desdeRecibidos.single, isNull);
  });

  test('pagina por lotes de 100 hasta agotar el servidor', () async {
    remoto.documentos = generar(250);

    final r = resumen(await repo.refrescarCatalogo());

    expect(r.nuevos, 250);
    expect(await entorno.filas(TablaAtractivo.tabla), hasLength(250));
    expect(remoto.desdeRecibidos, hasLength(3));
  });

  test(
    'un refresco posterior usa el cursor menos 2 min y es idempotente',
    () async {
      remoto.documentos = generar(3);
      await repo.refrescarCatalogo();
      remoto.desdeRecibidos.clear();

      final r = resumen(await repo.refrescarCatalogo());

      expect(
        remoto.desdeRecibidos.single,
        DateTime.utc(2026, 11, 1, 0, 0, 2).subtract(kMargenCursorCatalogo),
      );
      expect((r.nuevos, r.actualizados, r.desactivados), (0, 0, 0));
    },
  );

  test('aplica actualizaciones y bajas lógicas del servidor', () async {
    remoto.documentos = generar(2);
    await repo.refrescarCatalogo();
    remoto.documentos = [
      atractivoPrueba(
        id: 'atractivo_000',
        version: 2,
        activo: false,
        fecha: DateTime.utc(2026, 12),
      ),
      atractivoPrueba(
        id: 'atractivo_001',
        version: 2,
        nombre: 'Renombrado',
        fecha: DateTime.utc(2026, 12, 2),
      ),
    ];

    final r = resumen(await repo.refrescarCatalogo());

    expect((r.actualizados, r.desactivados), (1, 1));
    final catalogo =
        ((await repo.obtenerCatalogo()) as Exito<List<AtractivoTuristico>>)
            .valor;
    expect(catalogo.single.nombre, 'Renombrado');
  });

  test('sin conexión conserva la caché y devuelve el fallo', () async {
    remoto.documentos = generar(2);
    await repo.refrescarCatalogo();
    remoto.fallo = const SinConexionFailure();

    final r = await repo.refrescarCatalogo();

    expect((r as Fallo).failure, isA<SinConexionFailure>());
    final catalogo =
        ((await repo.obtenerCatalogo()) as Exito<List<AtractivoTuristico>>)
            .valor;
    expect(catalogo, hasLength(2));
  });

  test(
    'un fallo a mitad de paginación conserva los lotes ya aplicados',
    () async {
      remoto.documentos = generar(150);
      var llamadas = 0;
      final remotoIntermitente = _Intermitente(remoto, () => ++llamadas == 2);
      final repoInt = AtractivoRepositoryImpl(
        entorno.atractivos,
        entorno.metadatos,
        remotoIntermitente,
        RelojFijo(),
      );

      final r = await repoInt.refrescarCatalogo();

      expect((r as Fallo).failure, isA<TiempoAgotadoFailure>());
      expect(await entorno.filas(TablaAtractivo.tabla), hasLength(100));
    },
  );

  group('lectura', () {
    setUp(() async {
      remoto.documentos = generar(2);
      await repo.refrescarCatalogo();
    });

    test('obtenerPorId y obtenerPorEtiqueta', () async {
      final porId = await repo.obtenerPorId('atractivo_001');
      final porEtiqueta = await repo.obtenerPorEtiqueta('atractivo_000');
      expect((porId as Exito<AtractivoTuristico>).valor.nombre, 'Atractivo 1');
      expect(
        (porEtiqueta as Exito<AtractivoTuristico>).valor.id,
        'atractivo_000',
      );
    });

    test('un id inexistente es NoEncontrado', () async {
      final r = await repo.obtenerPorId('nada');
      expect((r as Fallo).failure, isA<NoEncontradoFailure>());
      final e = await repo.obtenerPorEtiqueta('nada');
      expect((e as Fallo).failure, isA<NoEncontradoFailure>());
    });

    test('filtra el catálogo por texto', () async {
      final r = await repo.obtenerCatalogo(
        filtro: const FiltroCatalogo(texto: 'atractivo 1'),
      );
      expect((r as Exito<List<AtractivoTuristico>>).valor, hasLength(1));
    });

    test('una fila corrupta se traduce a DatosInvalidos', () async {
      await entorno.db.update(
        TablaAtractivo.tabla,
        {TablaAtractivo.contenidoAr: 'no es json'},
        where: '${TablaAtractivo.id} = ?',
        whereArgs: ['atractivo_000'],
      );
      final r = await repo.obtenerPorId('atractivo_000');
      expect((r as Fallo).failure, isA<DatosInvalidosFailure>());
    });
  });

  group('administración', () {
    test('guardar confirma en remoto y actualiza la caché', () async {
      final a = atractivoPrueba(id: 'nuevo_atractivo');
      final r = await repo.guardar(a);
      expect(r, isA<Exito<AtractivoTuristico>>());
      expect(
        await entorno.atractivos.obtenerPorId('nuevo_atractivo'),
        isNotNull,
      );
    });

    test('guardar con fallo remoto no toca la caché', () async {
      remoto.fallo = const ConflictoFailure();
      final r = await repo.guardar(atractivoPrueba(id: 'nuevo_atractivo'));
      expect((r as Fallo).failure, isA<ConflictoFailure>());
      expect(await entorno.filas(TablaAtractivo.tabla), isEmpty);
    });

    test('desactivar aplica la baja lógica en la caché', () async {
      await entorno.atractivos.aplicarLote([
        atractivoPrueba(id: 'uno'),
      ], sincronizadoUtc: kAhoraPrueba);
      final r = await repo.desactivar(id: 'uno', versionEsperada: 1);
      expect(r, isA<Exito<void>>());
      expect((await entorno.atractivos.obtenerPorId('uno'))!.activo, isFalse);
    });

    test('subirImagen no está disponible en el plan Spark', () async {
      final r = await repo.subirImagen(
        atractivoId: 'uno',
        archivo: ArchivoSubida(
          nombre: 'a.jpg',
          bytes: Uint8List(1),
          tipoMime: 'image/jpeg',
        ),
      );
      expect((r as Fallo).failure, isA<ServicioNoDisponibleFailure>());
    });
  });
}

/// Falla (tiempo agotado) cuando [debeFallar] devuelve true.
class _Intermitente implements AtractivoRemoteDataSource {
  _Intermitente(this._base, this._debeFallar);

  final _RemotoFake _base;
  final bool Function() _debeFallar;

  @override
  Future<Resultado<List<AtractivoTuristico>>> obtenerLote({
    DateTime? desdeUtc,
    CursorCatalogo? despuesDe,
    int limite = kTamanoLoteCatalogo,
  }) async {
    if (_debeFallar()) return const Fallo(TiempoAgotadoFailure());
    return _base.obtenerLote(
      desdeUtc: desdeUtc,
      despuesDe: despuesDe,
      limite: limite,
    );
  }

  @override
  Future<Resultado<AtractivoTuristico>> guardar(AtractivoTuristico a) =>
      _base.guardar(a);

  @override
  Future<Resultado<AtractivoTuristico>> desactivar({
    required String id,
    required int versionEsperada,
  }) => _base.desactivar(id: id, versionEsperada: versionEsperada);
}
