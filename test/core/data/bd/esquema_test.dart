// TC-119: restricciones del esquema SQLite v1 (docs/03, sección 4).
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:sqflite/sqflite.dart';

import '../../../fakes/bd_prueba.dart';

const _fecha = '2026-11-26T12:00:00.000Z';

Map<String, Object?> _usuario(String id) => {
  TablaUsuario.id: id,
  TablaUsuario.nombre: 'Ana',
  TablaUsuario.rol: 'turista',
  TablaUsuario.fechaCreacionUtc: _fecha,
};

Map<String, Object?> _atractivo(String id, {String? etiqueta}) => {
  TablaAtractivo.id: id,
  TablaAtractivo.nombre: 'Nombre',
  TablaAtractivo.descripcionHistorica: 'Historia',
  TablaAtractivo.categoria: 'monumento',
  TablaAtractivo.latitud: -0.2,
  TablaAtractivo.longitud: -78.5,
  TablaAtractivo.etiquetaModelo: etiqueta,
  TablaAtractivo.version: 1,
  TablaAtractivo.fechaActualizacionUtc: _fecha,
  TablaAtractivo.fechaSincronizacionUtc: _fecha,
};

Map<String, Object?> _visita(String id, {String atractivo = 'a1'}) => {
  TablaVisita.id: id,
  TablaVisita.usuarioId: 'u1',
  TablaVisita.atractivoId: atractivo,
  TablaVisita.fechaUtc: _fecha,
  TablaVisita.origen: 'manual',
};

Map<String, Object?> _favorito() => {
  TablaFavorito.usuarioId: 'u1',
  TablaFavorito.atractivoId: 'a1',
  TablaFavorito.fechaUtc: _fecha,
};

Map<String, Object?> _cola({String operacion = 'crear'}) => {
  TablaCola.usuarioId: 'u1',
  TablaCola.entidad: 'visita',
  TablaCola.entidadId: 'v1',
  TablaCola.operacion: operacion,
  TablaCola.payload: '{}',
  TablaCola.proximoIntentoUtc: _fecha,
  TablaCola.fechaCreacionUtc: _fecha,
};

Map<String, Object?> _reconocimiento({double confianza = 0.9}) => {
  TablaReconocimiento.id: 'r1',
  TablaReconocimiento.usuarioId: 'u1',
  TablaReconocimiento.atractivoId: 'a1',
  TablaReconocimiento.etiqueta: 'et1',
  TablaReconocimiento.confianza: confianza,
  TablaReconocimiento.umbralAplicado: 0.8,
  TablaReconocimiento.versionModelo: '1.0.0',
  TablaReconocimiento.fechaUtc: _fecha,
};

final Matcher _violaRestriccion = throwsA(isA<DatabaseException>());

void main() {
  late Database db;

  setUp(() async {
    db = await abrirBdPrueba();
    await db.insert(TablaUsuario.tabla, _usuario('u1'));
    await db.insert(TablaAtractivo.tabla, _atractivo('a1', etiqueta: 'et1'));
  });

  tearDown(() => db.close());

  test('activa las claves foráneas al configurar', () async {
    final filas = await db.rawQuery('PRAGMA foreign_keys');
    expect(filas.first['foreign_keys'], 1);
  });

  test('crea todas las tablas e índices', () async {
    final filas = await db.rawQuery(
      "SELECT name, type FROM sqlite_master WHERE name NOT LIKE 'sqlite_%'",
    );
    Iterable<Object?> nombres(String tipo) =>
        filas.where((f) => f['type'] == tipo).map((f) => f['name']);
    expect(
      nombres('table'),
      containsAll([
        'usuario',
        'atractivo',
        'atractivo_imagen',
        'reconocimiento',
        'visita',
        'favorito',
        'ruta_cache',
        'cola_sincronizacion',
        'metadatos_sync',
      ]),
    );
    expect(
      nombres('index'),
      containsAll([
        'idx_atractivo_activo_nombre',
        'idx_visita_usuario_fecha',
        'idx_visita_usuario_atractivo',
        'idx_favorito_usuario_fecha',
        'idx_reconocimiento_usuario',
        'idx_cola_pendientes',
      ]),
    );
  });

  test('las constantes de columnas coinciden con el esquema', () async {
    final esperadas = <String, List<String>>{
      TablaUsuario.tabla: [
        TablaUsuario.id,
        TablaUsuario.nombre,
        TablaUsuario.rol,
        TablaUsuario.fechaCreacionUtc,
      ],
      TablaAtractivo.tabla: [
        TablaAtractivo.id,
        TablaAtractivo.nombre,
        TablaAtractivo.descripcionHistorica,
        TablaAtractivo.descripcionCultural,
        TablaAtractivo.categoria,
        TablaAtractivo.latitud,
        TablaAtractivo.longitud,
        TablaAtractivo.direccion,
        TablaAtractivo.contenidoAr,
        TablaAtractivo.textoNarracion,
        TablaAtractivo.etiquetaModelo,
        TablaAtractivo.idioma,
        TablaAtractivo.activo,
        TablaAtractivo.version,
        TablaAtractivo.fechaActualizacionUtc,
        TablaAtractivo.fechaSincronizacionUtc,
      ],
      TablaAtractivoImagen.tabla: [
        TablaAtractivoImagen.id,
        TablaAtractivoImagen.atractivoId,
        TablaAtractivoImagen.orden,
        TablaAtractivoImagen.rutaAsset,
        TablaAtractivoImagen.url,
      ],
      TablaReconocimiento.tabla: [
        TablaReconocimiento.id,
        TablaReconocimiento.usuarioId,
        TablaReconocimiento.atractivoId,
        TablaReconocimiento.etiqueta,
        TablaReconocimiento.confianza,
        TablaReconocimiento.umbralAplicado,
        TablaReconocimiento.versionModelo,
        TablaReconocimiento.fechaUtc,
      ],
      TablaVisita.tabla: [
        TablaVisita.id,
        TablaVisita.usuarioId,
        TablaVisita.atractivoId,
        TablaVisita.fechaUtc,
        TablaVisita.origen,
        TablaVisita.reconocimientoId,
      ],
      TablaFavorito.tabla: [
        TablaFavorito.usuarioId,
        TablaFavorito.atractivoId,
        TablaFavorito.fechaUtc,
      ],
      TablaRutaCache.tabla: [
        TablaRutaCache.id,
        TablaRutaCache.usuarioId,
        TablaRutaCache.atractivoDestinoId,
        TablaRutaCache.perfil,
        TablaRutaCache.origenLatitud,
        TablaRutaCache.origenLongitud,
        TablaRutaCache.distanciaMetros,
        TablaRutaCache.duracionSegundos,
        TablaRutaCache.geometria,
        TablaRutaCache.fechaCalculoUtc,
      ],
      TablaCola.tabla: [
        TablaCola.id,
        TablaCola.usuarioId,
        TablaCola.entidad,
        TablaCola.entidadId,
        TablaCola.operacion,
        TablaCola.payload,
        TablaCola.intentos,
        TablaCola.proximoIntentoUtc,
        TablaCola.estado,
        TablaCola.ultimoError,
        TablaCola.fechaCreacionUtc,
      ],
      TablaMetadatosSync.tabla: [
        TablaMetadatosSync.clave,
        TablaMetadatosSync.valor,
      ],
    };
    for (final entrada in esperadas.entries) {
      final info = await db.rawQuery('PRAGMA table_info(${entrada.key})');
      expect(
        info.map((f) => f['name']).toSet(),
        entrada.value.toSet(),
        reason: entrada.key,
      );
    }
  });

  group('PRIMARY KEY y UNIQUE', () {
    test('rechaza id duplicado en atractivo', () {
      expect(
        db.insert(TablaAtractivo.tabla, _atractivo('a1', etiqueta: 'otra')),
        _violaRestriccion,
      );
    });

    test('etiqueta_modelo es única pero admite varios NULL', () async {
      await db.insert(TablaAtractivo.tabla, _atractivo('a2'));
      await db.insert(TablaAtractivo.tabla, _atractivo('a3'));
      expect(
        db.insert(TablaAtractivo.tabla, _atractivo('a4', etiqueta: 'et1')),
        _violaRestriccion,
      );
    });

    test('atractivo_imagen: único por (atractivo, orden)', () async {
      final fila = {
        TablaAtractivoImagen.atractivoId: 'a1',
        TablaAtractivoImagen.orden: 0,
        TablaAtractivoImagen.rutaAsset: 'a.jpg',
      };
      await db.insert(TablaAtractivoImagen.tabla, fila);
      expect(db.insert(TablaAtractivoImagen.tabla, fila), _violaRestriccion);
    });

    test('favorito: clave primaria compuesta', () async {
      await db.insert(TablaFavorito.tabla, _favorito());
      expect(db.insert(TablaFavorito.tabla, _favorito()), _violaRestriccion);
    });

    test('cola: una operación vigente por entidad', () async {
      await db.insert(TablaCola.tabla, _cola());
      expect(db.insert(TablaCola.tabla, _cola()), _violaRestriccion);
    });

    test('ruta_cache: una ruta por (usuario, destino, perfil)', () async {
      final fila = {
        TablaRutaCache.id: 'x1',
        TablaRutaCache.usuarioId: 'u1',
        TablaRutaCache.atractivoDestinoId: 'a1',
        TablaRutaCache.perfil: 'a_pie',
        TablaRutaCache.origenLatitud: -0.2,
        TablaRutaCache.origenLongitud: -78.5,
        TablaRutaCache.distanciaMetros: 1,
        TablaRutaCache.duracionSegundos: 1,
        TablaRutaCache.geometria: '[]',
        TablaRutaCache.fechaCalculoUtc: _fecha,
      };
      await db.insert(TablaRutaCache.tabla, fila);
      expect(
        db.insert(TablaRutaCache.tabla, {...fila, TablaRutaCache.id: 'x2'}),
        _violaRestriccion,
      );
    });
  });

  group('CHECK', () {
    test('rechaza latitud fuera de rango', () {
      final fila = _atractivo('a9')..[TablaAtractivo.latitud] = 91.0;
      expect(db.insert(TablaAtractivo.tabla, fila), _violaRestriccion);
    });

    test('rechaza categoría desconocida y versión menor que 1', () {
      final categoria = _atractivo('a9')..[TablaAtractivo.categoria] = 'otra';
      final version = _atractivo('a8')..[TablaAtractivo.version] = 0;
      expect(db.insert(TablaAtractivo.tabla, categoria), _violaRestriccion);
      expect(db.insert(TablaAtractivo.tabla, version), _violaRestriccion);
    });

    test('rechaza fechas sin sufijo Z', () {
      final fila = _visita('v1')
        ..[TablaVisita.fechaUtc] = '2026-11-26T12:00:00';
      expect(db.insert(TablaVisita.tabla, fila), _violaRestriccion);
    });

    test('rechaza origen de visita inválido', () {
      final fila = _visita('v1')..[TablaVisita.origen] = 'telepatia';
      expect(db.insert(TablaVisita.tabla, fila), _violaRestriccion);
    });

    test('imagen: exige asset o url, y la url debe ser https', () {
      final sinNada = {
        TablaAtractivoImagen.atractivoId: 'a1',
        TablaAtractivoImagen.orden: 0,
      };
      final http = {
        TablaAtractivoImagen.atractivoId: 'a1',
        TablaAtractivoImagen.orden: 1,
        TablaAtractivoImagen.url: 'http://inseguro.ec/a.jpg',
      };
      expect(db.insert(TablaAtractivoImagen.tabla, sinNada), _violaRestriccion);
      expect(db.insert(TablaAtractivoImagen.tabla, http), _violaRestriccion);
    });

    test('reconocimiento: confianza entre 0 y 1', () {
      expect(
        db.insert(TablaReconocimiento.tabla, _reconocimiento(confianza: 1.5)),
        _violaRestriccion,
      );
    });

    test('cola: operación acotada', () {
      expect(
        db.insert(TablaCola.tabla, _cola(operacion: 'actualizar')),
        _violaRestriccion,
      );
    });

    test('cola: estado acotado e intentos no negativos', () {
      final estado = _cola()..[TablaCola.estado] = 'rota';
      final intentos = _cola()..[TablaCola.intentos] = -1;
      expect(db.insert(TablaCola.tabla, estado), _violaRestriccion);
      expect(db.insert(TablaCola.tabla, intentos), _violaRestriccion);
    });

    test('usuario: nombre de 1 a 80 caracteres', () {
      final fila = _usuario('u2')..[TablaUsuario.nombre] = '';
      expect(db.insert(TablaUsuario.tabla, fila), _violaRestriccion);
    });
  });

  group('FOREIGN KEY', () {
    test('visita exige un atractivo existente', () {
      expect(
        db.insert(TablaVisita.tabla, _visita('v1', atractivo: 'no_existe')),
        _violaRestriccion,
      );
    });

    test('RESTRICT: no se puede borrar un atractivo con visitas', () async {
      await db.insert(TablaVisita.tabla, _visita('v1'));
      expect(
        db.delete(
          TablaAtractivo.tabla,
          where: '${TablaAtractivo.id} = ?',
          whereArgs: ['a1'],
        ),
        _violaRestriccion,
      );
    });

    test('CASCADE: borrar el usuario borra sus datos locales', () async {
      await db.insert(TablaVisita.tabla, _visita('v1'));
      await db.insert(TablaFavorito.tabla, _favorito());
      await db.insert(TablaCola.tabla, _cola());
      await db.delete(TablaUsuario.tabla);
      for (final tabla in [
        TablaVisita.tabla,
        TablaFavorito.tabla,
        TablaCola.tabla,
      ]) {
        expect(await db.query(tabla), isEmpty, reason: tabla);
      }
    });

    test('CASCADE: borrar un atractivo borra sus imágenes', () async {
      await db.insert(TablaAtractivoImagen.tabla, {
        TablaAtractivoImagen.atractivoId: 'a1',
        TablaAtractivoImagen.orden: 0,
        TablaAtractivoImagen.rutaAsset: 'a.jpg',
      });
      await db.delete(TablaAtractivo.tabla);
      expect(await db.query(TablaAtractivoImagen.tabla), isEmpty);
    });

    test('SET NULL: borrar el reconocimiento conserva la visita', () async {
      await db.insert(TablaReconocimiento.tabla, _reconocimiento());
      await db.insert(
        TablaVisita.tabla,
        _visita('v1')..[TablaVisita.reconocimientoId] = 'r1',
      );
      await db.delete(TablaReconocimiento.tabla);
      final visita = (await db.query(TablaVisita.tabla)).single;
      expect(visita[TablaVisita.reconocimientoId], isNull);
    });
  });
}
