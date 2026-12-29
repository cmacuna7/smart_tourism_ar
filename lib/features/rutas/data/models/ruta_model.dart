import 'dart:convert';
import 'dart:math' as math;

import 'package:smart_tourism_ar/core/data/bd/conversiones_sql.dart';
import 'package:smart_tourism_ar/core/data/bd/fechas_sqlite.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/coordenada.dart';
import 'package:smart_tourism_ar/features/rutas/domain/entities/ruta.dart';

/// Decimales con que se guarda el origen en la caché local (privacidad,
/// plan 7.1): 3 decimales son unos 110 m.
const int kDecimalesOrigenCache = 3;

/// `10 ^ kDecimalesOrigenCache`.
const int _factorRedondeoOrigen = 1000;

/// Los puntos iniciales de la geometría a menos de esta distancia del origen
/// no se guardan: el primero revelaría el origen exacto (M-3, plan 7.1).
const double kRadioRecorteOrigenMetros = 110;

/// La caché guarda la distancia redondeada a 100 m y la duración a minutos
/// enteros (en segundos, múltiplos de 60): con el origen redondeado y la
/// geometría recortada, los valores exactos permitirían reconstruir el punto
/// de partida. El cálculo en vivo no se ve afectado (devuelve valores exactos);
/// la lectura desde caché los muestra aproximados, como una estimación.
const int kPasoDistanciaCacheMetros = 100;
const int kPasoDuracionCacheSegundos = 60;

const double _radioTierraMetros = 6371000;

/// Mapeo `Ruta` a `ruta_cache`. El destino no se guarda: se obtiene del
/// atractivo por `atractivo_destino_id`.
abstract final class RutaModel {
  static Map<String, Object?> aMap(Ruta ruta, {required String usuarioId}) => {
    TablaRutaCache.id: ruta.id,
    TablaRutaCache.usuarioId: usuarioId,
    TablaRutaCache.atractivoDestinoId: ruta.atractivoDestinoId,
    TablaRutaCache.perfil: enumASql(ruta.perfil),
    TablaRutaCache.origenLatitud: _redondear(ruta.origen.latitud),
    TablaRutaCache.origenLongitud: _redondear(ruta.origen.longitud),
    TablaRutaCache.distanciaMetros: _aMultiplo(
      ruta.distanciaMetros,
      kPasoDistanciaCacheMetros,
    ),
    TablaRutaCache.duracionSegundos: _aMultiplo(
      ruta.duracionSegundos,
      kPasoDuracionCacheSegundos,
    ),
    TablaRutaCache.geometria: geometriaAJson(
      _sinOrigenExacto(ruta.geometria, ruta.origen),
    ),
    TablaRutaCache.fechaCalculoUtc: fechaASql(ruta.fechaCalculoUtc),
  };

  static Ruta deMap(Map<String, Object?> fila, {required Coordenada destino}) {
    return Ruta(
      id: fila.texto(TablaRutaCache.id),
      usuarioId: fila.texto(TablaRutaCache.usuarioId),
      atractivoDestinoId: fila.texto(TablaRutaCache.atractivoDestinoId),
      origen: Coordenada(
        latitud: fila.real(TablaRutaCache.origenLatitud),
        longitud: fila.real(TablaRutaCache.origenLongitud),
      ),
      destino: destino,
      distanciaMetros: fila.entero(TablaRutaCache.distanciaMetros),
      duracionSegundos: fila.entero(TablaRutaCache.duracionSegundos),
      perfil: enumDeSql(PerfilRuta.values, fila.texto(TablaRutaCache.perfil)),
      geometria: geometriaDeJson(fila.texto(TablaRutaCache.geometria)),
      fechaCalculoUtc: fila.fecha(TablaRutaCache.fechaCalculoUtc),
    );
  }

  /// JSON de la polilínea como lista de `[longitud, latitud]` (GeoJSON).
  static String geometriaAJson(List<Coordenada> geometria) => jsonEncode([
    for (final punto in geometria) [punto.longitud, punto.latitud],
  ]);

  /// Lanza `FormatException` si el JSON no es una lista de pares numéricos.
  static List<Coordenada> geometriaDeJson(String texto) {
    final json = jsonDecode(texto);
    if (json is! List<Object?>) {
      throw FormatException('La geometría no es una lista', texto);
    }
    return json.map(_puntoDeJson).toList();
  }

  static Coordenada _puntoDeJson(Object? punto) {
    if (punto is! List<Object?> || punto.length != 2) {
      throw FormatException('Punto de geometría inválido', punto.toString());
    }
    return Coordenada(
      latitud: (punto[1]! as num).toDouble(),
      longitud: (punto[0]! as num).toDouble(),
    );
  }

  /// Quita los puntos iniciales a menos de [kRadioRecorteOrigenMetros] del
  /// origen. Conserva al menos el último punto (el destino).
  static List<Coordenada> _sinOrigenExacto(
    List<Coordenada> geometria,
    Coordenada origen,
  ) {
    var inicio = 0;
    while (inicio < geometria.length - 1 &&
        _distanciaMetros(geometria[inicio], origen) <
            kRadioRecorteOrigenMetros) {
      inicio++;
    }
    return geometria.sublist(inicio);
  }

  /// Distancia de círculo máximo (haversine) en metros.
  static double _distanciaMetros(Coordenada a, Coordenada b) {
    final dLat = _radianes(b.latitud - a.latitud);
    final dLon = _radianes(b.longitud - a.longitud);
    final h =
        math.pow(math.sin(dLat / 2), 2) +
        math.cos(_radianes(a.latitud)) *
            math.cos(_radianes(b.latitud)) *
            math.pow(math.sin(dLon / 2), 2);
    return 2 * _radioTierraMetros * math.asin(math.sqrt(h.toDouble()));
  }

  static double _radianes(double grados) => grados * math.pi / 180;

  static int _aMultiplo(int valor, int paso) => (valor / paso).round() * paso;

  static double _redondear(double valor) =>
      (valor * _factorRedondeoOrigen).round() / _factorRedondeoOrigen;
}
