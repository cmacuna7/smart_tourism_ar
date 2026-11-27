/// Versión actual del esquema SQLite.
const int kVersionEsquema = 1;

/// Condición de fecha UTC estricta, de longitud fija: `yyyy-MM-ddTHH:mm:ss.SSSZ`
/// (lo que produce `fechaASql`). `GLOB` distingue mayúsculas, a diferencia de
/// `LIKE`, y la longitud evita sufijos como `...Zbasura`.
String _fechaUtc(String columna) =>
    'length($columna) = 24 AND $columna GLOB '
    "'[0-9][0-9][0-9][0-9]-[01][0-9]-[0-3][0-9]"
    "T[0-2][0-9]:[0-5][0-9]:[0-5][0-9].[0-9][0-9][0-9]Z'";

/// DDL de la versión 1 (docs/03, sección 4.1), una sentencia por `execute`.
/// Declarativo (v1 sin publicar: se endurece en sitio): las restricciones
/// también viven en la base (ADR 0002).
final List<String> sentenciasEsquemaV1 = [
  '''
CREATE TABLE usuario (
  id                  TEXT NOT NULL PRIMARY KEY,
  nombre              TEXT NOT NULL CHECK (length(nombre) BETWEEN 1 AND 80),
  rol                 TEXT NOT NULL CHECK (rol IN ('turista', 'administrador')),
  fecha_creacion_utc  TEXT NOT NULL CHECK (${_fechaUtc('fecha_creacion_utc')})
)''',
  '''
CREATE TABLE atractivo (
  id                        TEXT NOT NULL PRIMARY KEY,
  nombre                    TEXT NOT NULL CHECK (length(nombre) BETWEEN 1 AND 120),
  descripcion_historica     TEXT NOT NULL,
  descripcion_cultural      TEXT NOT NULL DEFAULT '',
  categoria                 TEXT NOT NULL CHECK (categoria IN
                              ('monumento', 'sitio_historico', 'museo', 'naturaleza', 'otro')),
  latitud                   REAL NOT NULL CHECK (latitud BETWEEN -90 AND 90),
  longitud                  REAL NOT NULL CHECK (longitud BETWEEN -180 AND 180),
  direccion                 TEXT,
  contenido_ar              TEXT,
  texto_narracion           TEXT NOT NULL DEFAULT '',
  etiqueta_modelo           TEXT UNIQUE,
  idioma                    TEXT NOT NULL DEFAULT 'es',
  activo                    INTEGER NOT NULL DEFAULT 1 CHECK (activo IN (0, 1)),
  version                   INTEGER NOT NULL CHECK (version >= 1),
  fecha_actualizacion_utc   TEXT NOT NULL CHECK (${_fechaUtc('fecha_actualizacion_utc')}),
  fecha_sincronizacion_utc  TEXT NOT NULL CHECK (${_fechaUtc('fecha_sincronizacion_utc')})
)''',
  '''
CREATE TABLE atractivo_imagen (
  id           INTEGER PRIMARY KEY AUTOINCREMENT,
  atractivo_id TEXT NOT NULL REFERENCES atractivo (id) ON DELETE CASCADE,
  orden        INTEGER NOT NULL CHECK (orden >= 0),
  ruta_asset   TEXT,
  url          TEXT CHECK (url IS NULL OR url GLOB 'https://?*'),
  CHECK (ruta_asset IS NOT NULL OR url IS NOT NULL),
  UNIQUE (atractivo_id, orden)
)''',
  '''
CREATE TABLE reconocimiento (
  id              TEXT NOT NULL PRIMARY KEY,
  usuario_id      TEXT NOT NULL REFERENCES usuario (id) ON DELETE CASCADE,
  atractivo_id    TEXT NOT NULL REFERENCES atractivo (id) ON DELETE RESTRICT,
  etiqueta        TEXT NOT NULL,
  confianza       REAL NOT NULL CHECK (confianza BETWEEN 0 AND 1),
  umbral_aplicado REAL NOT NULL CHECK (umbral_aplicado BETWEEN 0 AND 1),
  version_modelo  TEXT NOT NULL,
  fecha_utc       TEXT NOT NULL CHECK (${_fechaUtc('fecha_utc')})
)''',
  '''
CREATE TABLE visita (
  id                TEXT NOT NULL PRIMARY KEY,
  usuario_id        TEXT NOT NULL REFERENCES usuario (id) ON DELETE CASCADE,
  atractivo_id      TEXT NOT NULL REFERENCES atractivo (id) ON DELETE RESTRICT,
  fecha_utc         TEXT NOT NULL CHECK (${_fechaUtc('fecha_utc')}),
  origen            TEXT NOT NULL CHECK (origen IN ('reconocimiento', 'manual', 'geolocalizacion')),
  reconocimiento_id TEXT REFERENCES reconocimiento (id) ON DELETE SET NULL
)''',
  '''
CREATE TABLE favorito (
  usuario_id   TEXT NOT NULL REFERENCES usuario (id) ON DELETE CASCADE,
  atractivo_id TEXT NOT NULL REFERENCES atractivo (id) ON DELETE RESTRICT,
  fecha_utc    TEXT NOT NULL CHECK (${_fechaUtc('fecha_utc')}),
  PRIMARY KEY (usuario_id, atractivo_id)
)''',
  '''
CREATE TABLE ruta_cache (
  id                    TEXT NOT NULL PRIMARY KEY,
  usuario_id            TEXT NOT NULL REFERENCES usuario (id) ON DELETE CASCADE,
  atractivo_destino_id  TEXT NOT NULL REFERENCES atractivo (id) ON DELETE CASCADE,
  perfil                TEXT NOT NULL CHECK (perfil IN ('a_pie', 'en_coche')),
  origen_latitud        REAL NOT NULL CHECK (origen_latitud BETWEEN -90 AND 90),
  origen_longitud       REAL NOT NULL CHECK (origen_longitud BETWEEN -180 AND 180),
  distancia_metros      INTEGER NOT NULL CHECK (distancia_metros >= 0),
  duracion_segundos     INTEGER NOT NULL CHECK (duracion_segundos >= 0),
  geometria             TEXT NOT NULL,
  fecha_calculo_utc     TEXT NOT NULL CHECK (${_fechaUtc('fecha_calculo_utc')}),
  UNIQUE (usuario_id, atractivo_destino_id, perfil)
)''',
  '''
CREATE TABLE cola_sincronizacion (
  id                   INTEGER PRIMARY KEY AUTOINCREMENT,
  usuario_id           TEXT NOT NULL REFERENCES usuario (id) ON DELETE CASCADE,
  entidad              TEXT NOT NULL CHECK (entidad IN ('visita', 'favorito', 'reconocimiento')),
  entidad_id           TEXT NOT NULL,
  operacion            TEXT NOT NULL CHECK (operacion IN ('crear', 'eliminar')),
  payload              TEXT NOT NULL,
  intentos             INTEGER NOT NULL DEFAULT 0 CHECK (intentos >= 0),
  proximo_intento_utc  TEXT NOT NULL CHECK (${_fechaUtc('proximo_intento_utc')}),
  estado               TEXT NOT NULL DEFAULT 'pendiente'
                         CHECK (estado IN ('pendiente', 'en_proceso', 'fallida')),
  ultimo_error         TEXT,
  fecha_creacion_utc   TEXT NOT NULL CHECK (${_fechaUtc('fecha_creacion_utc')}),
  UNIQUE (usuario_id, entidad, entidad_id)
)''',
  '''
CREATE TABLE metadatos_sync (
  clave TEXT NOT NULL PRIMARY KEY,
  valor TEXT NOT NULL
)''',
];

/// Índices de la versión 1 (docs/03, sección 4.2), solo para consultas reales.
const List<String> sentenciasIndicesV1 = [
  'CREATE INDEX idx_atractivo_activo_nombre ON atractivo (activo, nombre COLLATE NOCASE)',
  'CREATE INDEX idx_visita_usuario_fecha ON visita (usuario_id, fecha_utc DESC)',
  'CREATE INDEX idx_visita_usuario_atractivo ON visita (usuario_id, atractivo_id, fecha_utc DESC)',
  'CREATE INDEX idx_favorito_usuario_fecha ON favorito (usuario_id, fecha_utc DESC)',
  'CREATE INDEX idx_reconocimiento_usuario ON reconocimiento (usuario_id, fecha_utc DESC)',
  'CREATE INDEX idx_cola_pendientes ON cola_sincronizacion (usuario_id, estado, proximo_intento_utc)',
];
