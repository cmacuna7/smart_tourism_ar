/// Nombres de tablas y columnas de SQLite como constantes (ADR 0002).
/// El esquema de referencia está en `esquema.dart` (docs/03, sección 4.1).
abstract final class TablaUsuario {
  static const String tabla = 'usuario';
  static const String id = 'id';
  static const String nombre = 'nombre';
  static const String rol = 'rol';
  static const String fechaCreacionUtc = 'fecha_creacion_utc';
}

abstract final class TablaAtractivo {
  static const String tabla = 'atractivo';
  static const String id = 'id';
  static const String nombre = 'nombre';
  static const String descripcionHistorica = 'descripcion_historica';
  static const String descripcionCultural = 'descripcion_cultural';
  static const String categoria = 'categoria';
  static const String latitud = 'latitud';
  static const String longitud = 'longitud';
  static const String direccion = 'direccion';
  static const String contenidoAr = 'contenido_ar';
  static const String textoNarracion = 'texto_narracion';
  static const String etiquetaModelo = 'etiqueta_modelo';
  static const String idioma = 'idioma';
  static const String activo = 'activo';
  static const String version = 'version';
  static const String fechaActualizacionUtc = 'fecha_actualizacion_utc';
  static const String fechaSincronizacionUtc = 'fecha_sincronizacion_utc';
}

abstract final class TablaAtractivoImagen {
  static const String tabla = 'atractivo_imagen';
  static const String id = 'id';
  static const String atractivoId = 'atractivo_id';
  static const String orden = 'orden';
  static const String rutaAsset = 'ruta_asset';
  static const String url = 'url';
}

abstract final class TablaReconocimiento {
  static const String tabla = 'reconocimiento';
  static const String id = 'id';
  static const String usuarioId = 'usuario_id';
  static const String atractivoId = 'atractivo_id';
  static const String etiqueta = 'etiqueta';
  static const String confianza = 'confianza';
  static const String umbralAplicado = 'umbral_aplicado';
  static const String versionModelo = 'version_modelo';
  static const String fechaUtc = 'fecha_utc';
}

abstract final class TablaVisita {
  static const String tabla = 'visita';
  static const String id = 'id';
  static const String usuarioId = 'usuario_id';
  static const String atractivoId = 'atractivo_id';
  static const String fechaUtc = 'fecha_utc';
  static const String origen = 'origen';
  static const String reconocimientoId = 'reconocimiento_id';
}

abstract final class TablaFavorito {
  static const String tabla = 'favorito';
  static const String usuarioId = 'usuario_id';
  static const String atractivoId = 'atractivo_id';
  static const String fechaUtc = 'fecha_utc';
}

abstract final class TablaRutaCache {
  static const String tabla = 'ruta_cache';
  static const String id = 'id';
  static const String usuarioId = 'usuario_id';
  static const String atractivoDestinoId = 'atractivo_destino_id';
  static const String perfil = 'perfil';
  static const String origenLatitud = 'origen_latitud';
  static const String origenLongitud = 'origen_longitud';
  static const String distanciaMetros = 'distancia_metros';
  static const String duracionSegundos = 'duracion_segundos';
  static const String geometria = 'geometria';
  static const String fechaCalculoUtc = 'fecha_calculo_utc';
}

abstract final class TablaCola {
  static const String tabla = 'cola_sincronizacion';
  static const String id = 'id';
  static const String usuarioId = 'usuario_id';
  static const String entidad = 'entidad';
  static const String entidadId = 'entidad_id';
  static const String operacion = 'operacion';
  static const String payload = 'payload';
  static const String intentos = 'intentos';
  static const String proximoIntentoUtc = 'proximo_intento_utc';
  static const String estado = 'estado';
  static const String ultimoError = 'ultimo_error';
  static const String fechaCreacionUtc = 'fecha_creacion_utc';
}

abstract final class TablaMetadatosSync {
  static const String tabla = 'metadatos_sync';
  static const String clave = 'clave';
  static const String valor = 'valor';
}
