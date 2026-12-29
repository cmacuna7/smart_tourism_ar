// TC-119: mapeos Model <-> Entity <-> Map con bordes (nulos, fechas, JSON
// inválido, tipos incorrectos) y coherencia entre los enums de dominio y los
// CHECK del DDL.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/data/bd/conversiones_sql.dart';
import 'package:smart_tourism_ar/core/data/bd/ejecucion_local.dart';
import 'package:smart_tourism_ar/core/data/bd/fechas_sqlite.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/core/data/cola/entrada_cola_model.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/coordenada.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/tipo_entidad_sync.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/atractivos/data/datasources/remote/atractivo_remote_datasource.dart';
import 'package:smart_tourism_ar/features/atractivos/data/models/atractivo_model.dart';
import 'package:smart_tourism_ar/features/atractivos/data/models/contenido_ar_model.dart';
import 'package:smart_tourism_ar/features/atractivos/data/repositories/atractivo_repository_impl.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/contenido_ar.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/imagen_atractivo.dart';
import 'package:smart_tourism_ar/features/auth/data/models/usuario_model.dart';
import 'package:smart_tourism_ar/features/auth/domain/entities/usuario.dart';
import 'package:smart_tourism_ar/features/favoritos/data/models/favorito_model.dart';
import 'package:smart_tourism_ar/features/reconocimiento/data/models/reconocimiento_model.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/entities/reconocimiento.dart';
import 'package:smart_tourism_ar/features/rutas/data/models/ruta_model.dart';
import 'package:smart_tourism_ar/features/rutas/domain/entities/ruta.dart';
import 'package:smart_tourism_ar/features/visitas/data/models/visita_model.dart';
import 'package:smart_tourism_ar/features/visitas/domain/entities/visita.dart';

import '../../../fakes/datos_prueba.dart';
import '../../../fakes/entorno_bd.dart';
import '../../../fakes/reloj_fijo.dart';

void main() {
  group('fechas', () {
    test(
      'truncan a milisegundos y siempre terminan en Z con 24 caracteres',
      () {
        final conMicros = DateTime.utc(2026, 11, 26, 12, 0, 0, 123, 999);

        final texto = fechaASql(conMicros);

        expect(texto, '2026-11-26T12:00:00.123Z');
        expect(texto, hasLength(24));
        for (final fecha in [
          DateTime.utc(2026),
          DateTime.utc(1999, 12, 31, 23, 59, 59, 999),
          DateTime.utc(2026, 2, 28, 0, 0, 0, 1),
        ]) {
          expect(
            fechaASql(fecha),
            matches(RegExp(r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z$')),
          );
        }
      },
    );

    test('el texto ordena igual que el instante (con milisegundos)', () {
      final fechas = [
        DateTime.utc(2026, 1, 1, 0, 0, 0, 1),
        DateTime.utc(2026, 1, 1, 0, 0, 0, 10),
        DateTime.utc(2026, 1, 1, 0, 0, 1),
        DateTime.utc(2025, 12, 31, 23, 59, 59, 999),
      ];
      final porTexto = [...fechas]
        ..sort((a, b) => fechaASql(a).compareTo(fechaASql(b)));
      final porInstante = [...fechas]..sort();
      expect(porTexto, porInstante);
    });

    test('fechaDeSql acepta Z con y sin fracciones y devuelve UTC', () {
      expect(
        fechaDeSql('2026-11-26T12:00:00Z'),
        DateTime.utc(2026, 11, 26, 12),
      );
      expect(
        fechaDeSql('2026-11-26T12:00:00.5Z'),
        DateTime.utc(2026, 11, 26, 12, 0, 0, 500),
      );
      expect(fechaDeSql('2026-11-26T12:00:00.123456Z').isUtc, isTrue);
    });

    test('fechaDeSql rechaza texto vacío, basura y fechas sin zona', () {
      for (final malo in ['', 'ayer', '2026-11-26T12:00:00.000']) {
        expect(
          () => fechaDeSql(malo),
          throwsFormatException,
          reason: "'$malo'",
        );
      }
    });

    test('ida y vuelta conserva milisegundos y descarta microsegundos', () {
      final original = DateTime.utc(2026, 11, 26, 12, 0, 0, 123, 456);
      final vuelta = fechaDeSql(fechaASql(original));
      expect(vuelta, DateTime.utc(2026, 11, 26, 12, 0, 0, 123));
    });
  });

  group('conversiones de enums y filas', () {
    test('enumASql convierte camelCase a snake_case para todos los enums', () {
      expect(enumASql(CategoriaAtractivo.sitioHistorico), 'sitio_historico');
      expect(enumASql(PerfilRuta.aPie), 'a_pie');
      expect(enumASql(PerfilRuta.enCoche), 'en_coche');
      expect(enumASql(EstadoCola.enProceso), 'en_proceso');
      expect(enumASql(OrigenVisita.geolocalizacion), 'geolocalizacion');
      expect(enumASql(RolUsuario.administrador), 'administrador');
    });

    test('enumDeSql es sensible a mayúsculas y rechaza vacío', () {
      expect(
        enumDeSql(CategoriaAtractivo.values, 'museo'),
        CategoriaAtractivo.museo,
      );
      for (final malo in ['Museo', 'MUSEO', '', ' museo', 'sitioHistorico']) {
        expect(
          () => enumDeSql(CategoriaAtractivo.values, malo),
          throwsFormatException,
          reason: "'$malo'",
        );
      }
    });

    test('FilaSql: tipos numéricos, nulos y booleanos', () {
      final fila = <String, Object?>{
        'entero': 3,
        'real_int': 2,
        'real': 2.5,
        'texto': 'x',
        'nulo': null,
        'uno': 1,
        'cero': 0,
        'dos': 2,
        'double_en_entero': 1.0,
      };
      expect(fila.real('real_int'), 2.0);
      expect(fila.real('real'), 2.5);
      expect(fila.textoOpcional('nulo'), isNull);
      expect(fila.booleano('uno'), isTrue);
      expect(fila.booleano('cero'), isFalse);
      expect(fila.booleano('dos'), isFalse);
      expect(() => fila.entero('double_en_entero'), throwsFormatException);
      expect(() => fila.texto('nulo'), throwsFormatException);
      expect(() => fila.texto('no_existe'), throwsFormatException);
      expect(() => fila.textoOpcional('entero'), throwsFormatException);
      expect(() => fila.real('texto'), throwsFormatException);
      expect(() => fila.fecha('texto'), throwsFormatException);
    });

    test(
      'cada enum de dominio coincide con la lista del CHECK del DDL',
      () async {
        final entorno = await EntornoBd.crear(atractivos: []);
        addTearDown(entorno.cerrar);
        Future<Set<String>> valoresCheck(String tabla, String columna) async {
          final sql =
              (await entorno.db.rawQuery(
                    'SELECT sql FROM sqlite_master WHERE name = ?',
                    [tabla],
                  )).single['sql']!
                  as String;
          final lista = RegExp('\\b$columna\\s+IN\\s*\\(([^)]*)\\)')
              .firstMatch(sql)!
              .group(1)!;
          return RegExp("'([^']*)'")
              .allMatches(lista)
              .map((m) => m.group(1)!)
              .toSet();
        }

        Set<String> deEnum(List<Enum> valores) => valores.map(enumASql).toSet();

        expect(
          await valoresCheck('atractivo', 'categoria'),
          deEnum(CategoriaAtractivo.values),
        );
        expect(await valoresCheck('usuario', 'rol'), deEnum(RolUsuario.values));
        expect(
          await valoresCheck('visita', 'origen'),
          deEnum(OrigenVisita.values),
        );
        expect(
          await valoresCheck('ruta_cache', 'perfil'),
          deEnum(PerfilRuta.values),
        );
        expect(
          await valoresCheck('cola_sincronizacion', 'entidad'),
          deEnum(TipoEntidadSync.values),
        );
        expect(
          await valoresCheck('cola_sincronizacion', 'operacion'),
          deEnum(OperacionSync.values),
        );
        expect(
          await valoresCheck('cola_sincronizacion', 'estado'),
          deEnum(EstadoCola.values),
        );
      },
    );
  });

  group('AtractivoModel', () {
    AtractivoTuristico minimo() => AtractivoTuristico(
      id: 'abc',
      nombre: 'N',
      descripcionHistorica: 'H',
      descripcionCultural: '',
      categoria: CategoriaAtractivo.naturaleza,
      ubicacion: const Coordenada(latitud: -90, longitud: 180),
      imagenes: const [],
      textoNarracion: '',
      idioma: 'es',
      activo: false,
      version: 7,
      fechaActualizacionUtc: DateTime.utc(2026, 11, 26, 12, 0, 0, 5),
    );

    test('ida y vuelta con todos los opcionales nulos', () {
      final original = minimo();

      final fila = AtractivoModel.aMap(original, sincronizadoUtc: kAhoraPrueba);
      final vuelta = AtractivoModel.deMap(fila, const []);

      expect(fila[TablaAtractivo.direccion], isNull);
      expect(fila[TablaAtractivo.contenidoAr], isNull);
      expect(fila[TablaAtractivo.etiquetaModelo], isNull);
      expect(fila[TablaAtractivo.activo], 0);
      expect(vuelta.direccion, isNull);
      expect(vuelta.contenidoAr, isNull);
      expect(vuelta.etiquetaModelo, isNull);
      expect(vuelta.activo, isFalse);
      expect(vuelta.categoria, CategoriaAtractivo.naturaleza);
      expect(vuelta.ubicacion, original.ubicacion);
      expect(vuelta.version, 7);
      expect(vuelta.fechaActualizacionUtc, original.fechaActualizacionUtc);
      expect(vuelta.fechaActualizacionUtc.isUtc, isTrue);
    });

    test('las dos fechas se guardan con sufijo Z', () {
      final fila = AtractivoModel.aMap(minimo(), sincronizadoUtc: kAhoraPrueba);

      expect(fila[TablaAtractivo.fechaActualizacionUtc], endsWith('Z'));
      expect(fila[TablaAtractivo.fechaSincronizacionUtc], endsWith('Z'));
    });

    test('una fila con la fecha sin zona UTC lanza FormatException', () {
      final fila = AtractivoModel.aMap(minimo(), sincronizadoUtc: kAhoraPrueba)
        ..[TablaAtractivo.fechaActualizacionUtc] = '2026-11-26T12:00:00.000';

      expect(() => AtractivoModel.deMap(fila, const []), throwsFormatException);
    });

    test(
      'una fila con latitud entera (REAL almacenado como entero) se lee bien',
      () {
        final fila =
            AtractivoModel.aMap(minimo(), sincronizadoUtc: kAhoraPrueba)
              ..[TablaAtractivo.latitud] = -1
              ..[TablaAtractivo.longitud] = 2;

        final vuelta = AtractivoModel.deMap(fila, const []);

        expect(vuelta.ubicacion, const Coordenada(latitud: -1, longitud: 2));
      },
    );

    test('categoría desconocida o columna ausente: FormatException', () {
      final base = AtractivoModel.aMap(minimo(), sincronizadoUtc: kAhoraPrueba);

      expect(
        () => AtractivoModel.deMap({
          ...base,
          TablaAtractivo.categoria: 'playa',
        }, const []),
        throwsFormatException,
      );
      expect(
        () => AtractivoModel.deMap(
          {...base}..remove(TablaAtractivo.nombre),
          const [],
        ),
        throwsFormatException,
      );
    });

    test('imagenes: una fila por imagen, con asset y url a la vez si ambos existen', () {
      final a = atractivoPrueba(
        imagenes: [
          ImagenAtractivo(
            orden: 0,
            rutaAsset: 'assets/a.jpg',
            url: 'https://x.ec/a',
          ),
          ImagenAtractivo(orden: 1, url: 'https://x.ec/b'),
        ],
      );

      final filas = AtractivoModel.imagenesAMaps(a);

      expect(filas, hasLength(2));
      expect(filas[0][TablaAtractivoImagen.rutaAsset], 'assets/a.jpg');
      expect(filas[0][TablaAtractivoImagen.url], 'https://x.ec/a');
      expect(filas[1][TablaAtractivoImagen.rutaAsset], isNull);
      expect(
        filas.every(
          (f) => f[TablaAtractivoImagen.atractivoId] == 'atractivo_uno',
        ),
        isTrue,
      );
      final vuelta = AtractivoModel.deMap(
        AtractivoModel.aMap(a, sincronizadoUtc: kAhoraPrueba),
        filas,
      );
      expect(vuelta.imagenes.map((i) => i.orden), [0, 1]);
      expect(vuelta.imagenes.first.rutaAsset, 'assets/a.jpg');
    });

    test('sin imágenes: lista vacía', () {
      expect(AtractivoModel.imagenesAMaps(minimo()), isEmpty);
    });
  });

  group('ContenidoArModel (JSON inválido)', () {
    test('ida y vuelta con y sin modelo 3D, y con datos vacíos', () {
      for (final contenido in [
        ContenidoAr(titulo: 'T', datosClave: const []),
        ContenidoAr(titulo: 'T', datosClave: const ['a', 'ñ', '"comillas"']),
        ContenidoAr(
          titulo: 'T',
          datosClave: const ['d'],
          modelo3dUrl: 'https://x.ec/m.glb',
        ),
      ]) {
        final vuelta = ContenidoArModel.deJson(
          ContenidoArModel.aJson(contenido),
        );
        expect(vuelta!.titulo, contenido.titulo);
        expect(vuelta.datosClave, contenido.datosClave);
        expect(vuelta.modelo3dUrl, contenido.modelo3dUrl);
      }
      expect(ContenidoArModel.aJson(null), isNull);
      expect(ContenidoArModel.deJson(null), isNull);
    });

    test('la clave modelo3dUrl se omite si es nula', () {
      final json = jsonDecode(
        ContenidoArModel.aJson(ContenidoAr(titulo: 'T', datosClave: const []))!,
      ) as Map<String, Object?>;
      expect(json.containsKey('modelo3dUrl'), isFalse);
    });

    test('textos que no son un objeto con la forma esperada lanzan FormatException', () {
      for (final malo in [
        '',
        'no es json',
        '[]',
        '"texto"',
        '42',
        'null',
        '{}',
        '{"titulo": 1, "datosClave": []}',
        '{"titulo": "T"}',
        '{"titulo": "T", "datosClave": "x"}',
        '{"titulo": "T", "datosClave": [], "modelo3dUrl": 5}',
        '{"titulo": "T", "datosClave": []',
      ]) {
        expect(
          () => ContenidoArModel.deJson(malo),
          throwsFormatException,
          reason: malo,
        );
      }
    });

    test('elementos no textuales o violaciones de dominio lanzan TypeError o AssertionError', () {
      expect(
        () => ContenidoArModel.deJson('{"titulo":"T","datosClave":[1,2]}'),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => ContenidoArModel.deJson('{"titulo":"","datosClave":[]}'),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => ContenidoArModel.deJson(
          '{"titulo":"T","datosClave":["a","b","c","d","e","f"]}',
        ),
        throwsA(isA<AssertionError>()),
      );
    });

    test('el repositorio traduce un contenido_ar corrupto a DatosInvalidos, no a excepción', () async {
      final entorno = await EntornoBd.crear();
      addTearDown(entorno.cerrar);
      final repo = AtractivoRepositoryImpl(
        entorno.atractivos,
        entorno.metadatos,
        _RemotoVacio(),
        RelojFijo(),
      );
      for (final corrupto in [
        '{',
        '[1]',
        '{"titulo":"","datosClave":[]}',
        '{"titulo":"T","datosClave":[1]}',
      ]) {
        await entorno.db.update(TablaAtractivo.tabla, {
          TablaAtractivo.contenidoAr: corrupto,
        });

        final porId = await repo.obtenerPorId('atractivo_uno');
        final catalogo = await repo.obtenerCatalogo();

        expect(
          (porId as Fallo).failure,
          isA<DatosInvalidosFailure>(),
          reason: corrupto,
        );
        expect(
          (catalogo as Fallo).failure,
          isA<DatosInvalidosFailure>(),
          reason: corrupto,
        );
      }
    });
  });

  group('UsuarioModel, VisitaModel, FavoritoModel y ReconocimientoModel', () {
    test(
      'Usuario: ida y vuelta con ambos roles y el correo viene de la sesión',
      () {
        for (final rol in RolUsuario.values) {
          final usuario = usuarioPrueba(rol: rol);

          final fila = UsuarioModel.aMap(usuario);
          final vuelta = UsuarioModel.deMap(fila, correo: 'otro@correo.ec');

          expect(fila.containsKey('correo'), isFalse);
          expect(vuelta.rol, rol);
          expect(vuelta.correo, 'otro@correo.ec');
          expect(vuelta.fechaCreacionUtc, usuario.fechaCreacionUtc);
        }
      },
    );

    test('Usuario: rol desconocido o fecha sin Z falla', () {
      final fila = UsuarioModel.aMap(usuarioPrueba());

      expect(
        () => UsuarioModel.deMap({
          ...fila,
          TablaUsuario.rol: 'root',
        }, correo: 'a@b.ec'),
        throwsFormatException,
      );
      expect(
        () => UsuarioModel.deMap({
          ...fila,
          TablaUsuario.fechaCreacionUtc: '2026-01-02T03:04:05.006',
        }, correo: 'a@b.ec'),
        throwsFormatException,
      );
    });

    test(
      'Visita: cada origen y reconocimientoId nulo/no nulo hacen ida y vuelta',
      () {
        for (final origen in OrigenVisita.values) {
          for (final reconocimiento in [null, 'r1']) {
            final visita = Visita(
              id: 'v1',
              usuarioId: 'u1',
              atractivoId: 'a1',
              fechaUtc: DateTime.utc(2026, 1, 1, 0, 0, 0, 7),
              origen: origen,
              reconocimientoId: reconocimiento,
            );

            final vuelta = VisitaModel.deMap(VisitaModel.aMap(visita));

            expect(vuelta.origen, origen);
            expect(vuelta.reconocimientoId, reconocimiento);
            expect(vuelta.fechaUtc, visita.fechaUtc);
          }
        }
      },
    );

    test('Visita: el payload usa claves de Firestore y fecha con Z', () {
      final json = VisitaModel.aJson(visitaPrueba(reconocimientoId: 'r1'));

      expect(json.keys.toSet(), {
        'usuarioId',
        'atractivoId',
        'fechaUtc',
        'origen',
        'reconocimientoId',
      });
      expect(json['fechaUtc'], endsWith('Z'));
      expect(jsonDecode(jsonEncode(json)), json);
    });

    test('Favorito: payload exacto y fila sin tipo de fecha válido falla', () {
      final f = favoritoPrueba();

      expect(FavoritoModel.aJson(f), {
        'usuarioId': 'u1',
        'atractivoId': 'atractivo_uno',
        'fechaUtc': '2026-11-26T12:00:00.000Z',
      });
      expect(
        () => FavoritoModel.deMap({
          ...FavoritoModel.aMap(f),
          TablaFavorito.fechaUtc: 5,
        }),
        throwsFormatException,
      );
    });

    test(
      'Reconocimiento: confianza 0 y 1 (enteros en JSON) hacen ida y vuelta',
      () {
        for (final confianza in [0.0, 1.0, 0.123456789]) {
          final r = _reconocimientoCon(confianza);

          final vuelta = ReconocimientoModel.deMap(ReconocimientoModel.aMap(r));
          final json = jsonDecode(
            jsonEncode(ReconocimientoModel.aJson(r)),
          ) as Map<String, Object?>;

          expect(vuelta.confianza, confianza);
          expect((json['confianza']! as num).toDouble(), confianza);
          expect(json['fechaUtc'], endsWith('Z'));
        }
      },
    );

    test('Reconocimiento: una fila con confianza de tipo texto falla', () {
      final fila = ReconocimientoModel.aMap(reconocimientoPrueba())
        ..[TablaReconocimiento.confianza] = '0.9';

      expect(() => ReconocimientoModel.deMap(fila), throwsFormatException);
    });
  });

  group('RutaModel', () {
    test(
      'el origen se redondea a 3 decimales y el destino viene del atractivo',
      () {
        for (final (entrada, esperado) in [
          (-0.22345, -0.223),
          (-0.2226, -0.223),
          (-0.2224, -0.222),
          (0.0004, 0.0),
          (-78.51267, -78.513),
          (90.0, 90.0),
        ]) {
          final ruta = Ruta(
            id: 'r',
            atractivoDestinoId: 'a',
            origen: Coordenada(latitud: entrada, longitud: -78.5),
            destino: const Coordenada(latitud: 1, longitud: 1),
            distanciaMetros: 1,
            duracionSegundos: 1,
            perfil: PerfilRuta.enCoche,
            geometria: const [],
            fechaCalculoUtc: kAhoraPrueba,
          );

          final fila = RutaModel.aMap(ruta, usuarioId: 'u1');

          expect(
            fila[TablaRutaCache.origenLatitud],
            closeTo(esperado, 1e-9),
            reason: '$entrada',
          );
          expect(fila[TablaRutaCache.perfil], 'en_coche');
        }
      },
    );

    test('M-3: la caché guarda distancia a 100 m y duración en minutos '
        'enteros; el modelo en vivo no se toca', () {
      final base = rutaPrueba();
      for (final (metros, segundos, metrosEsp, segEsp) in [
        (1234, 1234, 1200, 1260),
        (1250, 90, 1300, 120),
        (49, 29, 0, 0),
        (1, 30, 0, 60),
      ]) {
        final ruta = Ruta(
          id: base.id,
          atractivoDestinoId: base.atractivoDestinoId,
          origen: base.origen,
          destino: base.destino,
          distanciaMetros: metros,
          duracionSegundos: segundos,
          perfil: base.perfil,
          geometria: base.geometria,
          fechaCalculoUtc: base.fechaCalculoUtc,
        );

        final fila = RutaModel.aMap(ruta, usuarioId: 'u1');

        expect(fila[TablaRutaCache.distanciaMetros], metrosEsp);
        expect(fila[TablaRutaCache.duracionSegundos], segEsp);
        expect(ruta.distanciaMetros, metros);
        expect(ruta.duracionSegundos, segundos);
      }
    });

    test('ida y vuelta de ruta y geometría, incluida la vacía', () {
      final ruta = rutaPrueba();
      final fila = RutaModel.aMap(ruta, usuarioId: 'u1');

      final vuelta = RutaModel.deMap(fila, destino: ruta.destino);

      // Corrección de expectativa M-3: el primer punto de `rutaPrueba` es el
      // origen exacto y ya no se guarda (queda el resto de la geometría).
      expect(vuelta.geometria, ruta.geometria.skip(1).toList());
      expect(vuelta.usuarioId, 'u1');
      expect(vuelta.distanciaMetros, 1200);
      expect(
        RutaModel.geometriaDeJson(RutaModel.geometriaAJson(const [])),
        isEmpty,
      );
    });

    test('geometría inválida: FormatException, TypeError o AssertionError según el defecto', () {
      for (final malo in [
        '',
        '{',
        'null',
        '{}',
        '"x"',
        '[1]',
        '[[1]]',
        '[[1,2,3]]',
      ]) {
        expect(
          () => RutaModel.geometriaDeJson(malo),
          throwsFormatException,
          reason: malo,
        );
      }
      expect(
        () => RutaModel.geometriaDeJson('[["a","b"]]'),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => RutaModel.geometriaDeJson('[[null,1]]'),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => RutaModel.geometriaDeJson('[[0,95]]'),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => RutaModel.geometriaDeJson('[[190,0]]'),
        throwsA(isA<AssertionError>()),
      );
    });

    test(
      'ejecutarLocal traduce los tres tipos de error de mapeo a DatosInvalidos',
      () async {
        for (final texto in ['[[1]]', '[["a","b"]]', '[[0,95]]']) {
          final r = await ejecutarLocal(
            () async => RutaModel.geometriaDeJson(texto),
          );

          expect(
            (r as Fallo).failure,
            isA<DatosInvalidosFailure>(),
            reason: texto,
          );
        }
      },
    );
  });

  group('EntradaColaModel', () {
    EntradaColaModel entrada() => EntradaColaModel(
      usuarioId: 'u1',
      entidad: TipoEntidadSync.reconocimiento,
      entidadId: 'e1',
      operacion: OperacionSync.eliminar,
      payload: '{"k":"ñ"}',
      proximoIntentoUtc: DateTime.utc(2026, 1, 1, 0, 0, 0, 9),
      fechaCreacionUtc: DateTime.utc(2026),
      intentos: 4,
      estado: EstadoCola.fallida,
      ultimoError: 'x',
    );

    test('aMap no incluye el id y deMap restaura todos los campos', () {
      final original = entrada();

      final fila = original.aMap();
      final vuelta = EntradaColaModel.deMap({TablaCola.id: 3, ...fila});

      expect(fila.containsKey(TablaCola.id), isFalse);
      expect(vuelta.id, 3);
      expect(vuelta.entidad, TipoEntidadSync.reconocimiento);
      expect(vuelta.operacion, OperacionSync.eliminar);
      expect(vuelta.estado, EstadoCola.fallida);
      expect(vuelta.intentos, 4);
      expect(vuelta.ultimoError, 'x');
      expect(vuelta.payload, '{"k":"ñ"}');
      expect(vuelta.proximoIntentoUtc, original.proximoIntentoUtc);
    });

    test('valores desconocidos o ausentes lanzan FormatException', () {
      final base = {TablaCola.id: 1, ...entrada().aMap()};

      for (final (columna, valor) in [
        (TablaCola.entidad, 'ruta'),
        (TablaCola.operacion, 'borrar'),
        (TablaCola.estado, 'hecha'),
        (TablaCola.proximoIntentoUtc, '2026-01-01'),
        (TablaCola.intentos, '4'),
        (TablaCola.payload, null),
      ]) {
        expect(
          () => EntradaColaModel.deMap({...base, columna: valor}),
          throwsFormatException,
          reason: columna,
        );
      }
      expect(
        () => EntradaColaModel.deMap({...base}..remove(TablaCola.id)),
        throwsFormatException,
      );
    });

    test('el ultimoError nulo se conserva nulo', () {
      final fila = {
        TablaCola.id: 1,
        ...EntradaColaModel(
          usuarioId: 'u',
          entidad: TipoEntidadSync.visita,
          entidadId: 'v',
          operacion: OperacionSync.crear,
          payload: '{}',
          proximoIntentoUtc: kAhoraPrueba,
          fechaCreacionUtc: kAhoraPrueba,
        ).aMap(),
      };

      expect(EntradaColaModel.deMap(fila).ultimoError, isNull);
    });
  });
}

/// Reconocimiento con una confianza dada.
Reconocimiento _reconocimientoCon(double confianza) => Reconocimiento(
  id: 'r1',
  usuarioId: 'u1',
  atractivoId: 'atractivo_uno',
  etiqueta: 'atractivo_uno',
  confianza: confianza,
  umbralAplicado: 0.8,
  versionModelo: '1.0.0',
  fechaUtc: kAhoraPrueba,
);

class _RemotoVacio implements AtractivoRemoteDataSource {
  @override
  Future<Resultado<List<AtractivoTuristico>>> obtenerLote({
    DateTime? desdeUtc,
    CursorCatalogo? despuesDe,
    int limite = kTamanoLoteCatalogo,
  }) async => const Exito([]);

  @override
  Future<Resultado<AtractivoTuristico>> guardar(AtractivoTuristico a) async =>
      Exito(a);

  @override
  Future<Resultado<AtractivoTuristico>> desactivar({
    required String id,
    required int versionEsperada,
  }) async => Exito(atractivoPrueba(id: id));
}
