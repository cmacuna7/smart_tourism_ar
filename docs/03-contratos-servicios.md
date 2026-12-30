# Smart Tourism AR - Contratos de datos y servicios

Documentos relacionados: [Requisitos](01-requisitos.md) | [Diagramas](02-diagramas.md) | [Reglas del proyecto](../CLAUDE.md) | ADR: [0001](adr/0001-mapas-openstreetmap-flutter-map.md), [0002](adr/0002-persistencia-local-sqflite.md), [0003](adr/0003-reconocimiento-tflite-local.md).

Este documento define los contratos de `domain` (Dart puro), los esquemas de Firestore y SQLite, y los contratos con servicios externos. Los identificadores RF-nn y los supuestos S-nn y preguntas P-nn se definen en [01](01-requisitos.md). No contiene secretos: las claves, `google-services.json` y keystores quedan fuera del repositorio (CLAUDE.md sección 11).

Índice: 1 Resultado y Failure; 2 Entities; 3 Firestore; 4 SQLite; 5 Servicios externos; 6 Contratos de repositorio, puertos y UseCases; 7 Mapeo Entity, Firestore y SQLite.

## 1. Tipo de resultado y Failure

Viven en `lib/core/errors/` y son Dart puro (sin `flutter`, `firebase_*`, `sqflite` ni `dio`). Las excepciones de librerías se capturan en `data` y se traducen a `Failure`.

```dart
sealed class Resultado<T> {
  const Resultado();

  R when<R>({
    required R Function(T valor) exito,
    required R Function(Failure failure) fallo,
  }) =>
      switch (this) {
        Exito<T>(:final valor) => exito(valor),
        Fallo<T>(:final failure) => fallo(failure),
      };
}

final class Exito<T> extends Resultado<T> {
  const Exito(this.valor);
  final T valor;
}

final class Fallo<T> extends Resultado<T> {
  const Fallo(this.failure);
  final Failure failure;
}

sealed class Failure {
  const Failure(this.mensaje);
  final String mensaje; // texto apto para el usuario, sin detalles internos
}

final class SinConexionFailure extends Failure { const SinConexionFailure() : super('Sin conexión a internet'); }
final class TiempoAgotadoFailure extends Failure { const TiempoAgotadoFailure() : super('La operación tardó demasiado'); }
final class ServicioNoDisponibleFailure extends Failure { const ServicioNoDisponibleFailure() : super('Servicio no disponible'); }
final class LimiteDeUsoFailure extends Failure { const LimiteDeUsoFailure() : super('Demasiadas solicitudes'); }
final class CredencialesInvalidasFailure extends Failure { const CredencialesInvalidasFailure() : super('Correo o contraseña incorrectos'); }
final class UsuarioYaExisteFailure extends Failure { const UsuarioYaExisteFailure() : super('Ya existe una cuenta con ese correo'); }
final class DemasiadosIntentosFailure extends Failure { const DemasiadosIntentosFailure() : super('Demasiados intentos, espera un momento'); }
final class ValidacionFailure extends Failure {
  const ValidacionFailure(this.errores) : super('Datos inválidos');
  final Map<String, String> errores; // campo -> mensaje
}
final class NoAutorizadoFailure extends Failure { const NoAutorizadoFailure() : super('No tienes permisos para esta acción'); }
final class NoEncontradoFailure extends Failure { const NoEncontradoFailure() : super('No encontrado'); }
final class ConflictoFailure extends Failure { const ConflictoFailure() : super('El recurso cambió, recarga e intenta de nuevo'); }
final class PermisoDenegadoFailure extends Failure {
  const PermisoDenegadoFailure(this.permiso, {required this.permanente}) : super('Permiso denegado');
  final TipoPermiso permiso;
  final bool permanente; // "no volver a preguntar"
}
final class UbicacionNoDisponibleFailure extends Failure { const UbicacionNoDisponibleFailure() : super('Ubicación no disponible'); }
final class ModeloNoDisponibleFailure extends Failure { const ModeloNoDisponibleFailure() : super('El reconocimiento no está disponible'); }
final class RutaNoEncontradaFailure extends Failure { const RutaNoEncontradaFailure() : super('No hay una ruta disponible'); }
final class DatosInvalidosFailure extends Failure { const DatosInvalidosFailure() : super('Respuesta inválida del servicio'); } // respuesta externa mal formada
final class AlmacenamientoFailure extends Failure { const AlmacenamientoFailure() : super('Error de almacenamiento local'); }
final class DesconocidoFailure extends Failure { const DesconocidoFailure() : super('Ocurrió un error inesperado'); }
```

Reglas: nunca se lanzan excepciones desde repositorios hacia `domain`; "no reconocido" no es un `Failure`, es un resultado de negocio válido (`NoReconocido`, sección 6.2).

Paginación (valor común):

```dart
final class Pagina<T> {
  const Pagina({required this.elementos, this.cursorSiguiente});
  final List<T> elementos;
  final String? cursorSiguiente; // null = no hay más
}
```

## 2. Entities del dominio

Inmutables (`final`, constructores `const`), en `features/<feature>/domain/entities/`. Fechas siempre `DateTime` en UTC (`isUtc == true`).

```dart
enum RolUsuario { turista, administrador }
enum CategoriaAtractivo { monumento, sitioHistorico, museo, naturaleza, otro }
enum PerfilRuta { aPie, enCoche }
enum OrigenVisita { reconocimiento, manual, geolocalizacion }
enum TipoPermiso { camara, ubicacion }

final class Coordenada {
  const Coordenada({required this.latitud, required this.longitud}); // latitud -90..90, longitud -180..180
  final double latitud;
  final double longitud;
}

final class Usuario {
  const Usuario({required this.id, required this.nombre, required this.correo, required this.rol, required this.fechaCreacionUtc});
  final String id;               // uid de Firebase Auth
  final String nombre;           // 1..80 caracteres
  final String correo;
  final RolUsuario rol;
  final DateTime fechaCreacionUtc;
}

final class ImagenAtractivo {
  const ImagenAtractivo({required this.orden, this.rutaAsset, this.url})
      : assert(rutaAsset != null || url != null);
  final int orden;               // 0 = principal
  final String? rutaAsset;       // asset empaquetado en la app (MVP: funciona sin conexión)
  final String? url;             // URL https pública (alternativa; sin Firebase Storage)
}

final class ContenidoAr {
  const ContenidoAr({required this.titulo, required this.datosClave, this.modelo3dUrl});
  final String titulo;
  final List<String> datosClave; // máx. 5 elementos de hasta 140 caracteres
  final String? modelo3dUrl;     // Posterior (P-10)
}

final class AtractivoTuristico {
  const AtractivoTuristico({
    required this.id, required this.nombre, required this.descripcionHistorica,
    required this.descripcionCultural, required this.categoria, required this.ubicacion,
    required this.imagenes, required this.textoNarracion, required this.idioma,
    required this.activo, required this.version, required this.fechaActualizacionUtc,
    this.direccion, this.contenidoAr, this.etiquetaModelo,
  });
  final String id;               // slug estable: ^[a-z0-9_]{3,60}$
  final String nombre;           // 1..120
  final String descripcionHistorica;  // 1..5000
  final String descripcionCultural;   // 0..5000
  final CategoriaAtractivo categoria;
  final Coordenada ubicacion;
  final String? direccion;
  final List<ImagenAtractivo> imagenes;
  final ContenidoAr? contenidoAr;
  final String textoNarracion;   // 0..5000; vacío = sin narración
  final String? etiquetaModelo;  // etiqueta del modelo TFLite; única; null si no está entrenado
  final String idioma;           // 'es' en el MVP (S-11)
  final bool activo;             // baja lógica
  final int version;             // control optimista, empieza en 1
  final DateTime fechaActualizacionUtc;
}

final class Reconocimiento {
  const Reconocimiento({
    required this.id, required this.usuarioId, required this.atractivoId, required this.etiqueta,
    required this.confianza, required this.umbralAplicado, required this.versionModelo, required this.fechaUtc,
  });
  final String id;               // UUID v4 generado en el cliente
  final String usuarioId;
  final String atractivoId;
  final String etiqueta;
  final double confianza;        // 0..1
  final double umbralAplicado;   // 0..1
  final String versionModelo;    // p. ej. '1.0.0'
  final DateTime fechaUtc;
}

final class Ruta {
  const Ruta({
    required this.id, required this.atractivoDestinoId, required this.origen, required this.destino,
    required this.distanciaMetros, required this.duracionSegundos, required this.perfil,
    required this.geometria, required this.fechaCalculoUtc, this.usuarioId,
  });
  final String id;
  final String? usuarioId;
  final String atractivoDestinoId;
  final Coordenada origen;
  final Coordenada destino;
  final int distanciaMetros;     // >= 0
  final int duracionSegundos;    // >= 0
  final PerfilRuta perfil;
  final List<Coordenada> geometria; // polilínea
  final DateTime fechaCalculoUtc;
}

final class Visita {
  const Visita({
    required this.id, required this.usuarioId, required this.atractivoId, required this.fechaUtc,
    required this.origen, this.reconocimientoId,
  });
  final String id;               // UUID v4 generado en el cliente
  final String usuarioId;
  final String atractivoId;
  final DateTime fechaUtc;
  final OrigenVisita origen;
  final String? reconocimientoId;
}

final class Favorito {
  const Favorito({required this.usuarioId, required this.atractivoId, required this.fechaUtc});
  final String usuarioId;
  final String atractivoId;      // identidad: (usuarioId, atractivoId)
  final DateTime fechaUtc;
}
```

Value objects auxiliares del dominio (Dart puro): `FiltroCatalogo`, `SolicitudRuta`, `FotogramaImagen`, `PrediccionImagen`, `ConfiguracionReconocimiento`, `VentanaEstabilidad`, `EvaluacionFotograma`, `ResultadoReconocimiento`, `ResumenRefresco`, `ResumenSincronizacion`, `ArchivoSubida`. Se definen en la sección 6.

## 3. Esquemas de Cloud Firestore e índices

### 3.1 Colecciones y campos

Convenciones: fechas como `timestamp` (UTC); campos en `camelCase` español; ids definidos por el cliente de forma idempotente. Diagrama en [02, sección 1](02-diagramas.md#1-modelo-de-datos-en-cloud-firestore).

**`usuarios/{uid}`** (`uid` = Firebase Auth uid)

| Campo | Tipo | Req. | Restricciones |
|---|---|---|---|
| `nombre` | string | sí | 1 a 80 caracteres |
| `correo` | string | sí | igual al correo del token de Auth |
| `rol` | string | sí | `turista` o `administrador`; en la creación solo `turista`; inmutable para el propio usuario |
| `fechaCreacionUtc` | timestamp | sí | `request.time` (servidor) |

**`atractivos/{id}`** (`id` = slug `^[a-z0-9_]{3,60}$`)

| Campo | Tipo | Req. | Restricciones |
|---|---|---|---|
| `nombre` | string | sí | 1 a 120 |
| `descripcionHistorica` | string | sí | 1 a 5000 |
| `descripcionCultural` | string | sí | 0 a 5000 |
| `categoria` | string | sí | `monumento`, `sitio_historico`, `museo`, `naturaleza`, `otro` |
| `latitud` | number | sí | -90 a 90 |
| `longitud` | number | sí | -180 a 180 |
| `direccion` | string | no | hasta 200 |
| `imagenes` | array de map | no | cada map: `orden` (int), `rutaAsset` (string, opcional) y `url` (string https, opcional); al menos uno de los dos; máx. 10 |
| `contenidoAr` | map | no | `titulo` (string), `datosClave` (array de string, máx. 5), `modelo3dUrl` (string, opcional) |
| `textoNarracion` | string | sí | 0 a 5000 |
| `etiquetaModelo` | string | no | etiqueta del modelo TFLite; única en la práctica (no la garantiza Firestore) |
| `idioma` | string | sí | `es` |
| `activo` | boolean | sí | baja lógica |
| `version` | int | sí | 1 al crear; +1 en cada actualización |
| `fechaActualizacionUtc` | timestamp | sí | `request.time` (servidor); cursor de sincronización incremental |
| `actualizadoPor` | string | sí | uid del administrador |

**`usuarios/{uid}/visitas/{visitaId}`** (`visitaId` = UUID v4 del cliente)

| Campo | Tipo | Req. | Restricciones |
|---|---|---|---|
| `usuarioId` | string | sí | igual a `{uid}` |
| `atractivoId` | string | sí | debe existir en `atractivos` |
| `fechaUtc` | timestamp | sí | no mayor que `request.time` + 5 min |
| `origen` | string | sí | `reconocimiento`, `manual`, `geolocalizacion` |
| `reconocimientoId` | string | no | id de un `Reconocimiento` |

**`usuarios/{uid}/favoritos/{atractivoId}`** (el id del documento es el `atractivoId`)

| Campo | Tipo | Req. | Restricciones |
|---|---|---|---|
| `usuarioId` | string | sí | igual a `{uid}` |
| `atractivoId` | string | sí | igual al id del documento; debe existir en `atractivos` |
| `fechaUtc` | timestamp | sí | no mayor que `request.time` + 5 min |

**`usuarios/{uid}/reconocimientos/{reconocimientoId}`** (UUID v4 del cliente)

| Campo | Tipo | Req. | Restricciones |
|---|---|---|---|
| `usuarioId` | string | sí | igual a `{uid}` |
| `atractivoId` | string | sí | debe existir en `atractivos` |
| `etiqueta` | string | sí | 1 a 64 |
| `confianza` | number | sí | 0 a 1 |
| `umbralAplicado` | number | sí | 0 a 1 |
| `versionModelo` | string | sí | 1 a 32 |
| `fechaUtc` | timestamp | sí | no mayor que `request.time` + 5 min |

**`usuarios/{uid}/rutas/{rutaId}`**: opcional y no usada en el MVP (S-01). Si se habilita, mismos campos que `Ruta` con las mismas reglas de propietario.

Operaciones de datos (contrato lógico sobre Firestore):

| Operación | Autenticación | Autorización | Idempotencia | Paginación | Versionado |
|---|---|---|---|---|---|
| Leer catálogo (incremental) | Firebase Auth | Cualquier usuario autenticado | Lectura segura | `orderBy fechaActualizacionUtc, orderBy __name__`, `where fechaActualizacionUtc >= desde`, cursor compuesto `(fechaActualizacionUtc, id)` con `startAfterDocument` (un lote de siembra comparte fecha: un cursor solo por fecha perdería documentos), `limit 100` por lote, repetir hasta agotar; los documentos inválidos se omiten y se registran sin datos | Campo `version` del documento |
| Escribir atractivo | Firebase Auth | Solo `rol == administrador` (reglas) | `set` con id fijo (slug); la versión impide doble aplicación | n/a | `version` debe ser `anterior + 1` |
| Crear `Visita` o `Reconocimiento` | Firebase Auth | Propietario | id UUID del cliente; reintento con datos idénticos aceptado | Historial: `orderBy fechaUtc desc`, `limit` 20 (máx. 50), cursor `startAfter` | n/a |
| Crear o borrar `Favorito` | Firebase Auth | Propietario | id = `atractivoId`; crear dos veces es inocuo; borrar un inexistente es inocuo. Gana la última escritura por `fechaUtc`: lo resuelve el cliente con una transacción (lee y compara): un alta escribe si el documento no existe o su fecha es anterior (una baja antigua no puede borrar un alta más nueva); una baja con fecha anterior a la remota pierde y se alinea lo local solo si su entrada de cola sigue vigente. Las reglas aceptan crear un documento válido, reescribirlo idéntico, **reemplazarlo por otro válido con `fechaUtc` estrictamente posterior** y borrarlo | `orderBy fechaUtc desc`, `limit` 50 | n/a |

### 3.2 Índices

| Colección | Consulta | Índice | Estado |
|---|---|---|---|
| `atractivos` | `where fechaActualizacionUtc > x orderBy fechaActualizacionUtc` | Campo único (automático) | No requiere índice compuesto |
| `usuarios/{uid}/visitas` | `orderBy fechaUtc desc` | Campo único (automático) | No requiere índice compuesto |
| `usuarios/{uid}/favoritos` | `orderBy fechaUtc desc` | Campo único (automático) | No requiere índice compuesto |
| `usuarios/{uid}/reconocimientos` | `orderBy fechaUtc desc` | Campo único (automático) | No requiere índice compuesto |
| `usuarios/{uid}/visitas` | `where atractivoId == x orderBy fechaUtc desc` (historial por atractivo) | Compuesto: `atractivoId` ascendente, `fechaUtc` descendente, ámbito de colección | Solo si se implementa; el control de duplicados del MVP se hace en SQLite |

El filtrado por texto y categoría del catálogo se hace en SQLite, por lo que no se crean índices compuestos en `atractivos` (no hay consulta real que los justifique).

### 3.3 Reglas de seguridad propuestas

Principios: denegado por defecto; el usuario accede solo a sus subcolecciones; el catálogo solo se edita con rol administrador validado en servidor (CLAUDE.md sección 11). El rol se lee de `usuarios/{uid}.rol` (S-05, P-08).

La **única fuente** de las reglas es [`firebase/firestore.rules`](../firebase/firestore.rules); este documento ya no las copia (evita divergencias). Resumen de lo que hacen, con sus pruebas en `firebase/pruebas-reglas/test/`:

| Ruta | Lectura (`get` / `list`) | Escritura |
|---|---|---|
| `usuarios/{uid}` | solo el propietario (`get`); sin `list` | crear: propietario, `rol == turista`, `correo` igual al del token; actualizar: solo `nombre`, `rol` inalterado; sin borrado |
| `atractivos/{id}` | autenticado; `list` con `limit` <= 100 | solo administrador (`usuarios/{uid}.rol`), con validación completa del documento y `version` + 1 |
| `usuarios/{uid}/visitas`, `favoritos`, `reconocimientos` | solo el propietario; `list` con `limit` <= 50 | propietario, con validación de campos, `atractivoId` existente y fecha razonable; visitas y reconocimientos no se modifican (solo un reintento idéntico); el favorito admite reemplazo con fecha posterior; el propietario puede borrar |
| cualquier otra ruta | denegado | denegado |


Notas:
- `esAdmin()` consulta un documento por evaluación (coste de lectura y latencia aceptables en el MVP). Alternativa con custom claims en P-08.
- El rol no puede escalarse: la creación exige `turista` y la actualización exige `rol` inalterado; el primer administrador se asigna manualmente desde la consola.
- **Promoción del primer administrador (B-2)**: no se promueve por un correo escrito a mano. Procedimiento: la app todavía no envía el correo de verificación ni muestra el UID, así que la prueba de que la persona controla el correo se obtiene así: (1) desde la consola de Firebase (Authentication) se envía a ese correo un **restablecimiento de contraseña** y la persona lo completa (solo quien controla el buzón puede hacerlo); (2) la persona inicia sesión en la app con la nueva contraseña; (3) quien administra el proyecto comprueba que la cuenta tiene `emailVerified: true` con el Admin SDK o con `firebase auth:export` (comandos que ejecuta esa persona, no la app ni el agente) y anota el UID; (4) en Firestore, `usuarios/{UID}`, cambia `rol` a `administrador` a mano, dejando constancia (quién, cuándo, UID). Las reglas aún no exigen `email_verified` (decisión pendiente); por eso la comprobación es un paso del procedimiento y no una barrera técnica. Un administrador no puede promover a otro desde el cliente (las reglas lo niegan).
- `fechaUtc` de visitas y favoritos la fija el cliente (la escritura puede haberse encolado sin conexión), por eso las reglas la acotan (`fechaRazonable`: no más de 5 min en el futuro y no anterior a 2020).
- **Lecturas con límite (M-1)**: `get` y `list` están separados; `list` exige `limit` (`atractivos` <= 100; visitas, favoritos y reconocimientos <= 50) y una consulta sin límite o mayor se deniega. No hay `list` de `usuarios` ni consultas de grupo (`collectionGroup`) para nadie, administrador incluido. El cliente ya pide lotes de 100 (catálogo).
- **Favorito (H1)**: las reglas aceptan reemplazar un favorito solo por otro válido con `fechaUtc` estrictamente posterior (o idéntico, como reintento); una fecha igual con cambios, anterior o futura (más de 5 min) se deniega. La decisión de "gana la última escritura" sigue en la transacción del cliente.
- **Límite de expresiones**: Firestore evalúa como máximo 1000 expresiones por petición. `firestore.rules` valida las listas con expresiones regulares y sin `hasAll` redundante para que un documento máximo (10 imágenes, 5 datos, textos de 5000) quepa; hay una prueba con ese documento. Cualquier regla nueva sobre el catálogo debe volver a pasarla.
- `atractivoId` de visitas, reconocimientos y favoritos se valida con el slug `^[a-z0-9_]{3,60}$` antes de interpolarlo en `exists()`.
- Cada caso de estas reglas debe tener prueba con Firebase Emulator Suite (RNF-09, TC-078, TC-083).
- **Fuera de las reglas (I-5, I-1)**: `orden >= 0` de las imágenes no está en `firestore.rules` por el límite de expresiones; el cliente descarta los documentos con `orden` negativo (`validar_atractivo.dart`, "El orden de las imágenes no puede ser negativo"). El `offset` en consultas de `list` no se limita en las reglas: depende de App Check y se acepta como riesgo.
- Las reglas se revisan antes de publicar y se prueban en el emulador (`firebase emulators:exec`).

### 3.4 Firebase Storage no se usa (plan Spark) y persistencia de Firestore

- El proyecto usa el plan **Spark** (decisión Q-04): no hay Firebase Storage ni `storage.rules`. Las imágenes de los 5 atractivos van como **assets empaquetados** en la app o como **URL https públicas** guardadas en Firestore (`imagenes[].rutaAsset` y `imagenes[].url`). Los modelos 3D de AR son Posteriores.
- Si en el futuro se adopta Storage (plan Blaze), se recuperan las reglas de acceso y se redacta un ADR nuevo; este documento no las define.
- La persistencia local de Firestore se desactiva (`Settings(persistenceEnabled: false)`): el modo offline lo resuelve SQLite (ADR 0002); el catálogo se sirve desde SQLite y Firestore es solo la fuente remota.

## 4. Esquema SQLite (sqflite)

Reglas (ADR 0002): acceso solo desde `data/datasources/local/`; `PRAGMA foreign_keys = ON` en `onConfigure`; consultas parametrizadas; nombres de tablas y columnas como constantes. Fechas: `TEXT` ISO-8601 UTC con milisegundos y sufijo `Z` (`yyyy-MM-ddTHH:mm:ss.SSSZ`, longitud fija para que el orden lexicográfico sea cronológico). Diagrama en [02, sección 2](02-diagramas.md#2-modelo-de-datos-en-sqlite-sqflite).

### 4.1 DDL de la versión 1

Endurecimiento de la v1 (sin publicar, se modificó en sitio): toda clave de texto es `TEXT NOT NULL PRIMARY KEY` (en SQLite una `TEXT PRIMARY KEY` admite `NULL`); las fechas se validan con formato exacto de longitud fija y `GLOB` (distingue mayúsculas; `LIKE '%Z'` aceptaba `...z` y cualquier sufijo); la `url` con `GLOB 'https://?*'` (`LIKE` no distingue mayúsculas y aceptaba `https://` vacío). `FECHA_UTC(x)` es una abreviatura documental que el código expande (`_fechaUtc` en `esquema.dart`) a:

```sql
length(x) = 24 AND x GLOB '[0-9][0-9][0-9][0-9]-[01][0-9]-[0-3][0-9]T[0-2][0-9]:[0-5][0-9]:[0-5][0-9].[0-9][0-9][0-9]Z'
```

Es exactamente lo que produce `fechaASql` (`DateTime.toIso8601String()` en UTC con milisegundos).

```sql
-- onConfigure: PRAGMA foreign_keys = ON;

CREATE TABLE usuario (
  id                  TEXT NOT NULL PRIMARY KEY,
  nombre              TEXT NOT NULL CHECK (length(nombre) BETWEEN 1 AND 80),
  rol                 TEXT NOT NULL CHECK (rol IN ('turista', 'administrador')),
  fecha_creacion_utc  TEXT NOT NULL CHECK (FECHA_UTC(fecha_creacion_utc))
);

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
  contenido_ar              TEXT,               -- JSON serializado de ContenidoAr
  texto_narracion           TEXT NOT NULL DEFAULT '',
  etiqueta_modelo           TEXT UNIQUE,        -- varios NULL permitidos
  idioma                    TEXT NOT NULL DEFAULT 'es',
  activo                    INTEGER NOT NULL DEFAULT 1 CHECK (activo IN (0, 1)),
  version                   INTEGER NOT NULL CHECK (version >= 1),
  fecha_actualizacion_utc   TEXT NOT NULL CHECK (FECHA_UTC(fecha_actualizacion_utc)),
  fecha_sincronizacion_utc  TEXT NOT NULL CHECK (FECHA_UTC(fecha_sincronizacion_utc))
);

CREATE TABLE atractivo_imagen (
  id           INTEGER PRIMARY KEY AUTOINCREMENT,
  atractivo_id TEXT NOT NULL REFERENCES atractivo (id) ON DELETE CASCADE,
  orden        INTEGER NOT NULL CHECK (orden >= 0),
  ruta_asset   TEXT,                            -- asset empaquetado (offline)
  url          TEXT CHECK (url IS NULL OR url GLOB 'https://?*'),
  CHECK (ruta_asset IS NOT NULL OR url IS NOT NULL),
  UNIQUE (atractivo_id, orden)
);

CREATE TABLE reconocimiento (
  id              TEXT NOT NULL PRIMARY KEY,
  usuario_id      TEXT NOT NULL REFERENCES usuario (id) ON DELETE CASCADE,
  atractivo_id    TEXT NOT NULL REFERENCES atractivo (id) ON DELETE RESTRICT,
  etiqueta        TEXT NOT NULL,
  confianza       REAL NOT NULL CHECK (confianza BETWEEN 0 AND 1),
  umbral_aplicado REAL NOT NULL CHECK (umbral_aplicado BETWEEN 0 AND 1),
  version_modelo  TEXT NOT NULL,
  fecha_utc       TEXT NOT NULL CHECK (FECHA_UTC(fecha_utc))
);

CREATE TABLE visita (
  id                TEXT NOT NULL PRIMARY KEY,
  usuario_id        TEXT NOT NULL REFERENCES usuario (id) ON DELETE CASCADE,
  atractivo_id      TEXT NOT NULL REFERENCES atractivo (id) ON DELETE RESTRICT,
  fecha_utc         TEXT NOT NULL CHECK (FECHA_UTC(fecha_utc)),
  origen            TEXT NOT NULL CHECK (origen IN ('reconocimiento', 'manual', 'geolocalizacion')),
  reconocimiento_id TEXT REFERENCES reconocimiento (id) ON DELETE SET NULL
);

CREATE TABLE favorito (
  usuario_id   TEXT NOT NULL REFERENCES usuario (id) ON DELETE CASCADE,
  atractivo_id TEXT NOT NULL REFERENCES atractivo (id) ON DELETE RESTRICT,
  fecha_utc    TEXT NOT NULL CHECK (FECHA_UTC(fecha_utc)),
  PRIMARY KEY (usuario_id, atractivo_id)
);

CREATE TABLE ruta_cache (
  id                    TEXT NOT NULL PRIMARY KEY,
  usuario_id            TEXT NOT NULL REFERENCES usuario (id) ON DELETE CASCADE,
  atractivo_destino_id  TEXT NOT NULL REFERENCES atractivo (id) ON DELETE CASCADE,
  perfil                TEXT NOT NULL CHECK (perfil IN ('a_pie', 'en_coche')),
  origen_latitud        REAL NOT NULL CHECK (origen_latitud BETWEEN -90 AND 90),
  origen_longitud       REAL NOT NULL CHECK (origen_longitud BETWEEN -180 AND 180),
  distancia_metros      INTEGER NOT NULL CHECK (distancia_metros >= 0),
  duracion_segundos     INTEGER NOT NULL CHECK (duracion_segundos >= 0),
  geometria             TEXT NOT NULL,           -- JSON: lista de [longitud, latitud]
  fecha_calculo_utc     TEXT NOT NULL CHECK (FECHA_UTC(fecha_calculo_utc)),
  UNIQUE (usuario_id, atractivo_destino_id, perfil)  -- la última ruta sustituye a la anterior
);

CREATE TABLE cola_sincronizacion (
  id                   INTEGER PRIMARY KEY AUTOINCREMENT,
  usuario_id           TEXT NOT NULL REFERENCES usuario (id) ON DELETE CASCADE,
  entidad              TEXT NOT NULL CHECK (entidad IN ('visita', 'favorito', 'reconocimiento')),
  entidad_id           TEXT NOT NULL,            -- visita.id, atractivo_id del favorito o reconocimiento.id
  operacion            TEXT NOT NULL CHECK (operacion IN ('crear', 'eliminar')),
  payload              TEXT NOT NULL,            -- JSON con los datos de la operación (incluye fechaUtc)
  intentos             INTEGER NOT NULL DEFAULT 0 CHECK (intentos >= 0),
  proximo_intento_utc  TEXT NOT NULL CHECK (FECHA_UTC(proximo_intento_utc)),
  estado               TEXT NOT NULL DEFAULT 'pendiente'
                         CHECK (estado IN ('pendiente', 'en_proceso', 'fallida')),
  ultimo_error         TEXT,
  fecha_creacion_utc   TEXT NOT NULL CHECK (FECHA_UTC(fecha_creacion_utc)),
  UNIQUE (usuario_id, entidad, entidad_id)       -- una operación vigente por entidad
);

CREATE TABLE metadatos_sync (
  clave TEXT NOT NULL PRIMARY KEY,                        -- p. ej. 'ultima_sync_catalogo_utc'
  valor TEXT NOT NULL
);
```

Notas de diseño:
- `ON DELETE RESTRICT` hacia `atractivo` protege los datos del usuario: el catálogo local usa baja lógica (`activo = 0`) y nunca se borran filas.
- `etiqueta_modelo UNIQUE`: dos atractivos no pueden compartir etiqueta del modelo.
- No se usa `json_valid` en `CHECK` porque la extensión JSON1 depende de la versión de SQLite del dispositivo; el JSON se valida en el Model.
- `cola_sincronizacion` y la escritura de la entidad se hacen en una misma transacción corta, sin llamadas de red dentro.
- `usuario` no guarda el correo (S-15). Al cerrar sesión se borra la fila de `usuario` y, por `CASCADE`, sus datos locales.

### 4.2 Índices

Solo para consultas reales:

```sql
CREATE INDEX idx_atractivo_activo_nombre   ON atractivo (activo, nombre COLLATE NOCASE);          -- listado ordenado del catálogo
CREATE INDEX idx_visita_usuario_fecha      ON visita (usuario_id, fecha_utc DESC);                -- historial paginado
CREATE INDEX idx_visita_usuario_atractivo  ON visita (usuario_id, atractivo_id, fecha_utc DESC);  -- control de duplicados en 24 h
CREATE INDEX idx_favorito_usuario_fecha    ON favorito (usuario_id, fecha_utc DESC);              -- lista de favoritos
CREATE INDEX idx_reconocimiento_usuario    ON reconocimiento (usuario_id, fecha_utc DESC);        -- historial
CREATE INDEX idx_cola_pendientes           ON cola_sincronizacion (usuario_id, estado, proximo_intento_utc); -- siguiente lote
```

La búsqueda por texto no usa `LIKE` (en SQLite solo ignora mayúsculas ASCII): el catálogo completo se lee de SQLite y se filtra en Dart con `plegarTexto` (minúsculas, sin tildes ni diéresis, `ñ` equivale a `n`); con decenas de atractivos es irrelevante.

### 4.3 Versión de esquema y plan de migraciones

- `openDatabase(version: 1, onConfigure, onCreate, onUpgrade, onDowngrade)`; `onDowngrade` no soportado (error controlado).
- Cada migración vive en una función `migrarDeNaAN1`, se ejecuta en una transacción y se prueba con `sqflite_common_ffi` (RNF-19, TC-119).
- Compatibilidad hacia atrás (expand/contract): las versiones solo **añaden** columnas con `DEFAULT` o tablas nuevas; para cambios incompatibles se crea la tabla nueva, se copia, se verifica y se renombra en la misma transacción.
- Clasificación de tablas: **caché** (`atractivo`, `atractivo_imagen`, `ruta_cache`, `metadatos_sync`) se puede descartar y regenerar desde Firestore; **datos de usuario** (`usuario`, `visita`, `favorito`, `reconocimiento`, `cola_sincronizacion`) nunca se descartan en una migración.
- Cuando haga falta cambiar o quitar una restricción (SQLite no tiene `ALTER ... DROP CONSTRAINT`), reconstruir la tabla con el procedimiento de 12 pasos de SQLite: `PRAGMA foreign_keys = OFF` **fuera** de la transacción, crear la tabla nueva, copiar, borrar la antigua, renombrar, recrear índices, `PRAGMA foreign_key_check` y volver a activar `foreign_keys`. (Pendiente de implementar: hoy no hay migraciones.)
- Rollback: antes de migrar se mantiene la versión anterior de la app compatible con la columna añadida (solo se añade); si falla, la transacción se revierte y la app arranca con la versión previa. Roll-forward: publicar una nueva versión corregida.

| Versión | Cambio | Tipo | Notas |
|---|---|---|---|
| 1 | Esquema inicial de la sección 4.1 | Creación | MVP |
| 2 (ejemplo, no planificada) | `ALTER TABLE atractivo ADD COLUMN ... DEFAULT ...` | Expand | Una vez que todos los clientes la lean, se puede aplicar contract en una versión posterior |

## 5. Contratos de servicios externos

Todo cliente Dio usa timeouts explícitos: `connectTimeout` 5 s, `sendTimeout` 5 s, `receiveTimeout` 10 s (RNF-18), solo HTTPS, `User-Agent` identificable (RNF-20) y registro sin coordenadas exactas (RNF-11). El `User-Agent` es `SmartTourismAR/0.1 (+https://github.com/cmacuna7/smart_tourism_ar)` (la versión se toma de `pubspec.yaml`); el contacto es la URL del repositorio y no contiene datos personales de usuarios finales.

### 5.1 OSRM (rutas)

Spike S4 (2026-11-27): una petición real de 270 m en el Centro Histórico de Quito dio 42 s en `router.project-osrm.org` con `/foot/` y con `/driving/` (mismo resultado: es coche) y 217 s en `routing.openstreetmap.de/routed-foot` (velocidad de caminata). La política de uso del demo sigue sin garantías (S-17); el resto del contrato proviene del protocolo de OSRM.

| Elemento | Contrato |
|---|---|
| Método | `GET` |
| Ruta | `{base}/route/v1/{perfil}/{lonOrigen},{latOrigen};{lonDestino},{latDestino}` (el orden es longitud, latitud) |
| Base (verificada en el spike S4, 2026-11-27) | **A pie:** `https://routing.openstreetmap.de/routed-foot` (FOSSGIS). **En coche:** `https://router.project-osrm.org` (demo) o `https://routing.openstreetmap.de/routed-car`. Ambos son servicios públicos sin garantías, para desarrollo y demostración; para uso real, instancia propia (P-11). El demo `router.project-osrm.org` **ignora el perfil** del path y siempre calcula en coche |
| Perfil | `PerfilRuta.aPie` usa la base `routed-foot` y `PerfilRuta.enCoche` la base de coche. En `routed-foot` el segmento de perfil del path se escribe `driving` (el perfil lo define el servidor, no el path) |
| Query | `overview=full`, `geometries=geojson`, `steps=false`, `alternatives=false` |
| Autenticación | Ninguna (API pública) |
| Autorización | No aplica |
| Validaciones de entrada | Latitud -90..90, longitud -180..180, máximo 6 decimales; origen y destino distintos; solo se envía el origen del usuario al calcular una ruta |
| Paginación | No aplica |
| Idempotencia | `GET` seguro e idempotente; se puede reintentar |
| Versionado | `v1` en la ruta |
| Timeouts | connect 5 s, send 5 s, receive 10 s |
| Reintentos | Un reintento tras 1 s solo ante timeout o 5xx; ninguno ante 4xx; ninguno ante 429 |
| Límite de uso | Política de uso aceptable del servicio demo: uso ligero y sin garantías; propuesta de la app: máximo 1 petición por segundo, una petición simultánea (verificar la política vigente) |

Ejemplo de solicitud:

```
GET https://router.project-osrm.org/route/v1/driving/-78.5000,-0.2200;-78.5100,-0.2150?overview=full&geometries=geojson&steps=false
```

Ejemplo de respuesta (recortado):

```json
{
  "code": "Ok",
  "routes": [
    {
      "distance": 1234.5,
      "duration": 289.4,
      "geometry": {
        "type": "LineString",
        "coordinates": [[-78.5000, -0.2200], [-78.5050, -0.2180], [-78.5100, -0.2150]]
      }
    }
  ],
  "waypoints": [
    { "location": [-78.5000, -0.2200], "name": "" },
    { "location": [-78.5100, -0.2150], "name": "" }
  ]
}
```

Mapeo a `Ruta`: `distanciaMetros = round(routes[0].distance)`, `duracionSegundos = round(routes[0].duration)`, `geometria` = `geometry.coordinates` (invertido a latitud, longitud), `fechaCalculoUtc` = ahora en UTC.

| Condición | Señal | Failure en `data` |
|---|---|---|
| Sin red | `DioException` de conexión | `SinConexionFailure` |
| Timeout | `DioException` de timeout | `TiempoAgotadoFailure` |
| HTTP 429 | Estado 429 | `LimiteDeUsoFailure` |
| HTTP 5xx | Estado mayor o igual a 500 | `ServicioNoDisponibleFailure` |
| `code` = `NoRoute` | Cuerpo JSON (estado 200 o 400) | `RutaNoEncontradaFailure` |
| `code` = `InvalidQuery`, `InvalidUrl`, `NoSegment`, `TooBig` | Cuerpo JSON | `DatosInvalidosFailure` o `ValidacionFailure` según el caso |
| Respuesta sin `routes` o con campos nulos | Validación del Model | `DatosInvalidosFailure` |

### 5.2 Teselas de OpenStreetMap

| Elemento | Contrato |
|---|---|
| Plantilla | `https://tile.openstreetmap.org/{z}/{x}/{y}.png` |
| Cliente | `TileLayer` de `flutter_map` en un adaptador de `presentation` |
| User-Agent | Obligatorio e identificable: configurar `userAgentPackageName` con el `applicationId` de la app: `ec.edu.espe.smarttourismar` |
| Atribución | Visible en el mapa: "© OpenStreetMap contributors" con enlace |
| Caché | Caché en disco respetando las cabeceras HTTP, solo de teselas ya vistas por el usuario, sin precarga; la librería de caché se elige al implementar (P-03) |
| Descarga masiva | Prohibida: no precargar regiones grandes ni zooms altos (RNF-20) |
| Disponibilidad | Sin garantías; para uso real conviene un proveedor de teselas o servidor propio (ADR 0001) |
| Zoom | Mínimo 3, máximo 18 (propuesta) |
| Offline | Se muestran las teselas en caché; el resto con fondo neutro y aviso |

Política de uso: lo anterior resume las condiciones generales de uso del servidor de teselas de OSM conocidas por el autor; no se verificó en línea (S-17) y debe revisarse.

### 5.3 Modelo TensorFlow Lite

Cumple el ADR 0003. Implementación `ReconocedorTflite` en `data` con `tflite_flutter`, ejecutada en un isolate.

| Elemento | Contrato |
|---|---|
| Archivos (assets) | `assets/ml/modelo_atractivos.tflite`, `assets/ml/etiquetas.json` |
| Entrada | Tensor `[1, 224, 224, 3]`. Preprocesado: conversión del fotograma de cámara (YUV420 o NV21) a RGB, recorte central cuadrado, redimensionado a 224x224 y rotación según `rotacionGrados`. Normalización: `(pixel / 127.5) - 1` si el modelo es float32 (exportación habitual de Teachable Machine); sin normalizar si es cuantizado uint8. Se confirma inspeccionando el modelo exportado (S-09) |
| Salida | Tensor `[1, N]` float32 con probabilidades (softmax); `N` = clases de atractivos (3 a 5) más la clase "ninguno" |
| Etiquetas | El índice de salida corresponde a la entrada de `etiquetas.json` con ese `indice` |
| Clase ninguno | Etiqueta reservada `ninguno`, sin `atractivoId` |
| Umbral | `umbralConfianza` = 0.80 por defecto (propuesta), configurable; `fotogramasEstables` = 3; `margenMinimo` = 0.15 entre la primera y la segunda clase |
| Decisión | Tomar la clase de mayor probabilidad. Si es `ninguno`, o su confianza es menor al umbral, o el margen es insuficiente, el resultado es `NoReconocido`. Si no, es candidato; tras `fotogramasEstables` consecutivos con la misma etiqueta es `Reconocido` |
| Versión | `versionModelo` en formato semántico (`mayor.menor.parche`), tomada de `etiquetas.json`; se incrementa en cada reentrenamiento y se guarda en cada `Reconocimiento` |
| Frecuencia | Un fotograma cada 200 a 500 ms (2 a 5 fps), descartando los fotogramas que lleguen mientras hay una inferencia en curso |
| Errores | Carga fallida del modelo o de las etiquetas: `ModeloNoDisponibleFailure`; salida con forma inesperada: `DatosInvalidosFailure` |
| Liberación | `liberar()` cierra el intérprete e isolate al salir de la pantalla |

Formato de `assets/ml/etiquetas.json` con los 5 atractivos de Quito (P-01; coordenadas en [01, sección 1.3](01-requisitos.md#13-lista-de-atractivos-del-mvp)). La fecha de entrenamiento se completa al entrenar el modelo:

```json
{
  "versionModelo": "1.0.0",
  "fechaEntrenamiento": "<fecha UTC ISO-8601>",
  "entrada": { "ancho": 224, "alto": 224, "canales": 3, "normalizacion": "menos1_a_1" },
  "claseNinguno": "ninguno",
  "umbralPorDefecto": 0.80,
  "etiquetas": [
    { "indice": 0, "etiqueta": "ninguno", "atractivoId": null },
    { "indice": 1, "etiqueta": "basilica_voto_nacional", "atractivoId": "basilica_voto_nacional" },
    { "indice": 2, "etiqueta": "iglesia_compania_jesus", "atractivoId": "iglesia_compania_jesus" },
    { "indice": 3, "etiqueta": "monumento_independencia", "atractivoId": "monumento_independencia" },
    { "indice": 4, "etiqueta": "virgen_panecillo", "atractivoId": "virgen_panecillo" },
    { "indice": 5, "etiqueta": "mitad_del_mundo", "atractivoId": "mitad_del_mundo" }
  ]
}
```

Prueba de consistencia propuesta: cada `atractivoId` de `etiquetas.json` debe existir en el catálogo semilla y su `etiquetaModelo` debe coincidir con la etiqueta.

### 5.4 Firebase Auth e imágenes del catálogo (sin Storage)

**Firebase Auth** (proveedor correo y contraseña)

| Operación | Llamada del SDK (en `data`) | Resultado | Errores a `Failure` |
|---|---|---|---|
| Registro | `createUserWithEmailAndPassword`, luego creación de `usuarios/{uid}` con `rol = turista` | `Usuario` | `email-already-in-use` a `UsuarioYaExisteFailure`; `invalid-email` o `weak-password` a `ValidacionFailure`; `network-request-failed` a `SinConexionFailure` |
| Inicio de sesión | `signInWithEmailAndPassword` | `Usuario` (con el rol leído de Firestore, o de SQLite sin conexión) | `invalid-credential`, `user-not-found`, `wrong-password` a `CredencialesInvalidasFailure` (mensaje único); `too-many-requests` a `DemasiadosIntentosFailure`; `network-request-failed` a `SinConexionFailure` |
| Cierre de sesión | `signOut` y limpieza de datos locales | `void` | Cualquier error a `DesconocidoFailure` |
| Observación de sesión | `authStateChanges` | `Stream<Usuario?>` | - |

Reglas: la contraseña nunca se almacena ni se registra; el SDK administra los tokens; si falla la creación del documento `usuarios/{uid}` tras el registro, se reintenta en el siguiente inicio de sesión (autorreparación); la política de contraseña propuesta es de al menos 8 caracteres.

**Imágenes del catálogo (plan Spark, sin Firebase Storage)**

| Elemento | Contrato |
|---|---|
| Origen | `ImagenAtractivo.rutaAsset` (asset empaquetado en `assets/imagenes/atractivos/`, funciona sin conexión) o `ImagenAtractivo.url` (https público) |
| MVP | Las 5 imágenes de los atractivos van como assets; el catálogo semilla las referencia por `rutaAsset` |
| Carga de `url` | `Image.network` con caché en memoria; sin descarga con Dio ni `ruta_local` (supuesto S-12 modificado) |
| Validación | `url` debe empezar por `https://` (entidad, SQLite `CHECK` y reglas de Firestore) |
| Errores | Imagen no disponible: marcador de posición, sin fallo de la pantalla |

### 5.5 API turística externa (opcional, por definir)

No definida en el enunciado ni en los ADR (pregunta P-06). No forma parte del MVP. Si se adopta, se accederá detrás de un puerto de `domain` (por ejemplo `FuenteInformacionTuristica`) con Dio en `data`, con las condiciones siguientes:

- Autenticación según el proveedor; la clave fuera del repositorio y restringida por paquete y SHA-1 (CLAUDE.md sección 11).
- Timeouts de la sección 5 y reintentos solo en `GET` seguros.
- Validación estricta del esquema de la respuesta (datos externos no confiables) y límites de tamaño.
- Resultado en caché de SQLite para uso offline; sin datos personales en las consultas.
- Se documentará aquí el endpoint, parámetros, ejemplo de respuesta, errores y límites cuando se elija el proveedor.

## 6. Contratos de repositorio, puertos y UseCases

Todo en `domain` (Dart puro). Cada método devuelve `Resultado<T>`; el usuario actual se obtiene en los UseCases mediante `AuthRepository.usuarioActual` y se pasa explícitamente a los repositorios (autorización por recurso, verificable en pruebas).

### 6.1 AuthRepository

```dart
abstract class AuthRepository {
  Usuario? get usuarioActual;
  Stream<Usuario?> observarSesion();
  Future<Resultado<Usuario>> registrar({required String nombre, required String correo, required String contrasena});
  Future<Resultado<Usuario>> iniciarSesion({required String correo, required String contrasena});
  Future<Resultado<void>> cerrarSesion();
  Future<Resultado<void>> recuperarContrasena(String correo); // Posterior
}
```

### 6.2 ReconocimientoRepository y puerto ReconocedorImagenes

Se separan la inferencia (puerto) y la persistencia (repositorio), aclarando la redacción del ADR 0003.

```dart
final class FotogramaImagen {
  const FotogramaImagen({required this.bytes, required this.ancho, required this.alto, required this.formato, required this.rotacionGrados});
  final Uint8List bytes;          // dart:typed_data (Dart puro)
  final int ancho;
  final int alto;
  final FormatoPixel formato;     // enum: yuv420, nv21, rgba8888
  final int rotacionGrados;       // 0, 90, 180, 270
}

final class PrediccionImagen {
  const PrediccionImagen({required this.etiqueta, required this.confianza, required this.confianzaSegunda});
  final String etiqueta;
  final double confianza;         // 0..1
  final double confianzaSegunda;  // para el margen mínimo
}

abstract class ReconocedorImagenes {          // puerto; implementación ReconocedorTflite en data
  String get versionModelo;
  Future<Resultado<void>> inicializar();
  Future<Resultado<PrediccionImagen>> clasificar(FotogramaImagen fotograma);
  Future<void> liberar();
}

final class ConfiguracionReconocimiento {
  const ConfiguracionReconocimiento({
    this.umbralConfianza = 0.80, this.fotogramasEstables = 3, this.margenMinimo = 0.15,
    this.etiquetaNinguno = 'ninguno', this.tiempoSinCandidato = const Duration(seconds: 10),
  });
  final double umbralConfianza;
  final int fotogramasEstables;
  final double margenMinimo;
  final String etiquetaNinguno;
  final Duration tiempoSinCandidato;
}

final class VentanaEstabilidad {              // inmutable; la conserva el ViewModel
  const VentanaEstabilidad({this.etiqueta, this.consecutivos = 0});
  final String? etiqueta;
  final int consecutivos;
}

enum MotivoNoReconocido { claseNinguno, bajoUmbral, margenInsuficiente }

sealed class ResultadoReconocimiento {
  const ResultadoReconocimiento();
}
final class Reconocido extends ResultadoReconocimiento {
  const Reconocido({required this.reconocimiento, required this.atractivo});
  final Reconocimiento reconocimiento;
  final AtractivoTuristico atractivo;
}
final class CandidatoEnCurso extends ResultadoReconocimiento {
  const CandidatoEnCurso({required this.etiqueta, required this.consecutivos});
  final String etiqueta;
  final int consecutivos;
}
final class NoReconocido extends ResultadoReconocimiento {
  const NoReconocido(this.motivo);
  final MotivoNoReconocido motivo;
}

final class EvaluacionFotograma {
  const EvaluacionFotograma({required this.resultado, required this.ventana});
  final ResultadoReconocimiento resultado;
  final VentanaEstabilidad ventana;
}

abstract class ReconocimientoRepository {     // persistencia e historial
  Future<Resultado<void>> registrar(Reconocimiento reconocimiento);  // SQLite + cola de sincronización
  Future<Resultado<Pagina<Reconocimiento>>> listar({required String usuarioId, String? cursor, int limite = 20});
}
```

### 6.3 AtractivoRepository

```dart
final class FiltroCatalogo {
  const FiltroCatalogo({this.texto, this.categoria, this.soloActivos = true});
  final String? texto;                 // coincidencia en nombre, sin distinguir mayúsculas
  final CategoriaAtractivo? categoria; // Posterior
  final bool soloActivos;
}

final class ResumenRefresco {
  const ResumenRefresco({required this.nuevos, required this.actualizados, required this.desactivados});
  final int nuevos;
  final int actualizados;
  final int desactivados;
}

final class ArchivoSubida {
  const ArchivoSubida({required this.nombre, required this.bytes, required this.tipoMime});
  final String nombre;
  final Uint8List bytes;
  final String tipoMime;
}

abstract class AtractivoRepository {
  // Lectura offline-first: siempre desde SQLite
  // filtro.texto: coincidencia parcial por nombre sin distinguir mayúsculas ni tildes (ñ = n); se filtra en Dart (plegarTexto)
  Future<Resultado<List<AtractivoTuristico>>> obtenerCatalogo({FiltroCatalogo filtro = const FiltroCatalogo()});
  Future<Resultado<AtractivoTuristico>> obtenerPorId(String id);
  Future<Resultado<AtractivoTuristico>> obtenerPorEtiqueta(String etiquetaModelo);
  // Refresco incremental remoto a SQLite (SinConexionFailure o TiempoAgotadoFailure conservan la caché)
  // Aplica el lote del servidor (gana el servidor: si otra fila local tenía la misma etiquetaModelo, se la quita); máx. 50 lotes por llamada
  Future<Resultado<ResumenRefresco>> refrescarCatalogo();
  // Administración (RF-09); requieren conexión; autorización final en reglas del servidor
  Future<Resultado<AtractivoTuristico>> guardar(AtractivoTuristico atractivo); // ConflictoFailure si version desactualizada
  Future<Resultado<void>> desactivar({required String id, required int versionEsperada});
  Future<Resultado<ImagenAtractivo>> subirImagen({required String atractivoId, required ArchivoSubida archivo});
}
```

### 6.4 RutaRepository

```dart
final class SolicitudRuta {
  const SolicitudRuta({required this.origen, required this.atractivoDestinoId, required this.destino, required this.perfil});
  final Coordenada origen;
  final String atractivoDestinoId;
  final Coordenada destino;
  final PerfilRuta perfil;
}

abstract class RutaRepository {
  Future<Resultado<Ruta>> calcularRuta(SolicitudRuta solicitud);  // requiere conexión; guarda en ruta_cache
  Future<Resultado<Ruta?>> obtenerUltimaRuta({required String usuarioId, required String atractivoId, required PerfilRuta perfil});
}
```

### 6.5 VisitaRepository

```dart
abstract class VisitaRepository {
  /// Atómico (una transacción SQLite): inserta la visita y encola la operación solo si no existe
  /// otra visita del mismo atractivo con fechaUtc >= ventanaDesdeUtc. Devuelve false si ya había una.
  Future<Resultado<bool>> registrar(Visita visita, {required DateTime ventanaDesdeUtc});  // idempotente por id
  Future<Resultado<Visita?>> obtenerUltima({required String usuarioId, required String atractivoId});
  Future<Resultado<Pagina<Visita>>> listar({required String usuarioId, String? cursor, int limite = 20});
  Future<Resultado<void>> eliminar({required String usuarioId, required String visitaId});
}
```

### 6.6 FavoritoRepository

```dart
abstract class FavoritoRepository {
  Future<Resultado<void>> marcar(Favorito favorito);   // idempotente
  Future<Resultado<void>> desmarcar({required String usuarioId, required String atractivoId, required DateTime fechaUtc});
  Future<Resultado<bool>> esFavorito({required String usuarioId, required String atractivoId});
  Future<Resultado<Pagina<Favorito>>> listar({required String usuarioId, String? cursor, int limite = 50});
}
```

### 6.7 SincronizacionRepository

```dart
// TipoEntidadSync vive en core/domain/value_objects/tipo_entidad_sync.dart (lo usan core/data/cola y varias features)
enum TipoEntidadSync { visita, favorito, reconocimiento }

final class ResumenSincronizacion {
  const ResumenSincronizacion({required this.enviadas, required this.pendientes, required this.fallidas});
  final int enviadas;
  final int pendientes;
  final int fallidas;
}

abstract class SincronizacionRepository {
  Future<Resultado<ResumenSincronizacion>> sincronizarPendientes(String usuarioId); // backoff y conflictos según 02, sección 4; ninguna excepción cruza a domain (DesconocidoFailure)
  Future<void> esperarFin(); // completa cuando termina la ejecución en curso (ya hecho si no hay); no devuelve Resultado
  Future<Resultado<void>> reintentarFallidas(String usuarioId);
  Future<Resultado<void>> adelantarReintentosDeRed(String usuarioId); // red recuperada o vuelta a primer plano: hace vencer ya las pendiente con error de red/timeout y reactiva las fallida por timeout (< 7 días); no las de cuota ni autorización
  Future<Resultado<DateTime?>> proximoVencimiento(String usuarioId); // menor próximo intento entre pendiente y en_proceso, o null
  Stream<int> observarPendientes(String usuarioId);
  Future<Resultado<Set<String>>> idsPendientes({required String usuarioId, required TipoEntidadSync entidad});
}
```

Concurrencia: `sincronizarPendientes` no espera a una ejecución en curso (evita un interbloqueo si el despachador la llama): solo marca "repetir" con el usuario más reciente solicitado y devuelve 0 enviadas. Quien necesite el resultado final (p. ej. `CerrarSesion`) llama a `esperarFin()` y luego a `sincronizarPendientes`, todo dentro de su tope. Un envío en vuelo puede terminar tras el tope o tras el cierre de sesión: el despachador remoto debe ser idempotente. Una excepción del despachador cuenta como `DesconocidoFailure` recuperable (cuenta intento; llega a `fallida` tras 8). La recuperación de lo `en_proceso` ocurre una vez por proceso, en la primera pasada.

Riesgos residuales aceptados (B-7, S-13): (1) un `commit` de Firestore en vuelo puede completarse en el servidor después del timeout del cliente sin que la cola lo sepa; el reintento es idempotente (mismo id de documento, `set` y reglas por fecha), pero no hay marca de borrado remoto que lo distinga; (2) el temporizador del disparador se cancela al pasar a segundo plano (`paused`/`hidden`) y se reprograma al volver, pero una pasada ya iniciada puede terminar en segundo plano.

Disparador (N-1, N-2): el temporizador usa un suelo global `min(5 s x 2^n, 300 s)` con `n` pasadas seguidas sin enviar nada (se reinicia al enviar, ante un evento de red, escritura local, sesión o primer plano); sus disparos solo envían pendientes y refrescan el catálogo si pasaron 15 minutos. Al recuperar la red las entradas `pendiente` con último error de red o timeout (no de cuota) pasan a vencer ya (RNF-08). Las `fallida` por autorización o por timeouts se reactivan una vez por arranque si tienen menos de 7 días (I-6); además, un evento de red o la vuelta de segundo plano (el evento se marca y se consume justo antes de enviar, también si había una entrada en vuelo) devuelve a `pendiente` las `fallida` por timeout, no las de autorización; se identifican por el texto de `ultimo_error` (un código estable exigiría migrar el esquema). La caché de rutas guarda la distancia a 100 m y la duración en minutos enteros (M-3); el cálculo en vivo es exacto y la lectura de caché es una estimación.

Política de reintentos: espera = `min(2 s x 2^intentos, 300 s)` más jitter de hasta 20 %; máximo 8 intentos; errores no recuperables (`NoAutorizadoFailure` por `permission-denied`, `ValidacionFailure`, `DatosInvalidosFailure`) pasan a `fallida` sin reintentos automáticos, pero las `fallida` por autorización se reactivan **una vez por arranque/sesión**. `unauthenticated` y `failed-precondition` son recuperables (8 intentos); la falta de red, `resource-exhausted` (cuota; espera máxima) y los timeouts (hasta 8 seguidos por entrada) no gastan intentos y cortan la pasada; pasado el tope de timeouts la entrada cuenta como fallo normal y no bloquea a las siguientes.

### 6.8 Puertos de plataforma (domain)

Contratos para poder simular hardware en pruebas (CLAUDE.md sección 10). Implementados en `data` o en la capa de composición.

```dart
enum EstadoPermiso { concedido, denegado, denegadoPermanente }

abstract class PermisosPuerto {
  Future<EstadoPermiso> estado(TipoPermiso permiso);
  Future<EstadoPermiso> solicitar(TipoPermiso permiso);
  Future<bool> abrirAjustes();
}

abstract class SensorUbicacion {
  Future<Resultado<Coordenada>> obtenerUbicacionActual();       // PermisoDenegadoFailure o UbicacionNoDisponibleFailure
  Stream<Coordenada> observarUbicacion();                       // se cancela al salir de la pantalla
}

abstract class SensorOrientacion {                               // giroscopio y magnetómetro
  Stream<double> observarRumboGrados();                          // 0..360 respecto al norte
}

abstract class MonitorConectividad {
  Future<bool> get hayConexion;
  Stream<bool> observarConexion();
}

abstract class Reloj {                                           // fechas inyectables y siempre en UTC
  DateTime ahoraUtc();
}
```

Adaptadores de `presentation` (no pertenecen a `domain`; CLAUDE.md sección 3), listados por completitud:

```dart
abstract class NarradorVoz {                                     // implementación con flutter_tts
  Stream<EstadoNarracion> get estado;                            // inactivo, narrando, pausado, error
  Future<bool> admitePausa();                                    // false en Android API 24-25 (plan A-12)
  Future<FalloNarracion?> hablar(String texto);                  // null = empezó; sinVoz | sinMotor | fallo
  Future<void> pausar();
  Future<void> reanudar();
  Future<void> detener();
  Future<void> liberar();                                        // idempotente
}
// FalloNarracion devuelve el motivo en vez de Resultado<void>: Failure es de dominio y aquí el
// motivo decide el mensaje al usuario. Ver "Fase 3" en docs/plans/plan-arquitectura.md.

abstract class ServicioAr {                                      // implementación con ARCore
  Future<DisponibilidadAr> verificar();                          // disponible, requiereInstalacion, noSoportado
  Future<bool> solicitarInstalacion();
  Future<void> liberar();
}

abstract class CamaraFotogramas {                                // implementación con el plugin de cámara
  Future<Resultado<void>> abrir();                               // PermisoDenegadoFailure; inicializa el controlador
  Future<FotogramaImagen?> siguienteFotograma();                 // modelo pull: copia solo el próximo fotograma pedido; null si está cerrada
  Widget construirVistaPrevia();                                 // CameraPreview para la page
  Future<void> liberar();                                        // detiene el stream y libera la cámara; idempotente
}
```

Puerto de dominio nuevo (`core/domain/puertos`) y tipo de resultado del cierre de sesión:

```dart
abstract class GeneradorIds {                                    // implementación con el paquete uuid (v4)
  String nuevo();                                                // determinista en pruebas con un fake
}

sealed class ResultadoCierreSesion {}
final class SesionCerrada extends ResultadoCierreSesion {}
final class HayPendientes extends ResultadoCierreSesion {        // la UI ofrece "Cancelar" o "Cerrar sesión y descartar n"
  HayPendientes(this.cantidad);
  final int cantidad;
}
```

### 6.9 UseCases principales

Un UseCase = una acción de negocio, expuesta con `call()`.

| Feature | UseCase | Firma | RF |
|---|---|---|---|
| auth | `RegistrarTurista` | `Future<Resultado<Usuario>> call({required String nombre, required String correo, required String contrasena})` | RF-01 |
| auth | `IniciarSesion` | `Future<Resultado<Usuario>> call({required String correo, required String contrasena})` | RF-01 |
| auth | `CerrarSesion` | `Future<Resultado<ResultadoCierreSesion>> call({bool descartarPendientes = false})` | RF-01 |
| auth | `ObservarSesion` | `Stream<Usuario?> call()` | RF-01 |
| atractivos | `ObtenerCatalogo` | `Future<Resultado<List<AtractivoTuristico>>> call({FiltroCatalogo filtro = const FiltroCatalogo()})` | RF-02 |
| atractivos | `RefrescarCatalogo` | `Future<Resultado<ResumenRefresco>> call()` | RF-02 |
| atractivos | `ObtenerAtractivo` | `Future<Resultado<AtractivoTuristico>> call(String id)` | RF-02 |
| atractivos | `ListarAtractivosCercanos` | `Future<Resultado<List<AtractivoConDistancia>>> call({required Coordenada origen, double radioMetros = 5000})` (distancia de Haversine calculada en el dominio; `ValidacionFailure` si el radio no es finito y positivo o el origen no es finito) | RF-06 |
| reconocimiento | `ReconocerAtractivo` | `Future<Resultado<EvaluacionFotograma>> call({required FotogramaImagen fotograma, required VentanaEstabilidad ventana})`; aplica clase ninguno, umbral, margen y estabilidad; al confirmar, resuelve el atractivo y registra el `Reconocimiento` con `versionModelo` | RF-03 |
| rutas | `CalcularRutaAAtractivo` | `Future<Resultado<Ruta>> call({required String atractivoId, PerfilRuta perfil = PerfilRuta.aPie})`; obtiene el origen de `SensorUbicacion` | RF-07 |
| visitas | `RegistrarVisita` | `Future<Resultado<ResultadoRegistroVisita>> call({required String atractivoId, String? reconocimientoId})`; `ResultadoRegistroVisita` es `VisitaRegistrada(visita)` o `YaRegistradaRecientemente(visita)` (ventana de 24 h, S-03) | RF-08 |
| visitas | `ListarVisitas` | `Future<Resultado<Pagina<Visita>>> call({String? cursor, int limite = 20})` | RF-08 |
| favoritos | `AlternarFavorito` | `Future<Resultado<bool>> call(String atractivoId)`; devuelve el nuevo estado | RF-08 |
| favoritos | `ListarFavoritos` | `Future<Resultado<Pagina<Favorito>>> call({String? cursor, int limite = 50})` | RF-08 |
| sincronización | `SincronizarPendientes` | `Future<Resultado<ResumenSincronizacion>> call()` | RF-08 |
| sincronización | `ObservarPendientes` | `Stream<int> call()` | RF-08 |
| admin | `GuardarAtractivo` | `Future<Resultado<AtractivoTuristico>> call(AtractivoTuristico atractivo)`; valida rol (`NoAutorizadoFailure`) y campos de forma explícita con `validarAtractivo(CandidatoAtractivo)` (`ValidacionFailure(errores por campo)`; reutilizable para documentos remotos en F2); los `assert` de la entidad son solo red de seguridad de desarrollo; el servidor tiene la última palabra | RF-09 |
| admin | `DesactivarAtractivo` | `Future<Resultado<void>> call({required String id, required int versionEsperada})` | RF-09 |
| admin | `SubirImagenAtractivo` | `Future<Resultado<ImagenAtractivo>> call({required String atractivoId, required ArchivoSubida archivo})` | RF-09 |

Nota: `AtractivoConDistancia` es un value object de dominio (`AtractivoTuristico atractivo`, `double distanciaMetros`). La narración (RF-05) y el AR (RF-04) no tienen UseCase propio: consumen `textoNarracion` y `contenidoAr` de la ficha mediante los adaptadores `NarradorVoz` y `ServicioAr`.

## 7. Mapeo Entity, Firestore y SQLite

Colecciones y tablas: `Usuario` (`usuarios/{uid}`, `usuario`), `AtractivoTuristico` (`atractivos/{id}`, `atractivo` y `atractivo_imagen`), `Reconocimiento` (`usuarios/{uid}/reconocimientos/{id}`, `reconocimiento`), `Ruta` (opcional `usuarios/{uid}/rutas/{id}`, `ruta_cache`), `Visita` (`usuarios/{uid}/visitas/{id}`, `visita`), `Favorito` (`usuarios/{uid}/favoritos/{atractivoId}`, `favorito`).

Transformaciones comunes: `DateTime` UTC a `Timestamp` en Firestore y a `TEXT` ISO-8601 con `Z` en SQLite; enums a `String` en snake_case (`sitio_historico`, `a_pie`); `Coordenada` a dos campos numéricos (`latitud`, `longitud`); `bool` a `INTEGER` 0 o 1 en SQLite.

### Usuario

| Entity | Firestore | SQLite | Notas |
|---|---|---|---|
| `id` | id del documento | `usuario.id` | uid de Auth |
| `nombre` | `nombre` | `nombre` | |
| `correo` | `correo` | no se guarda | Minimización (S-15) |
| `rol` | `rol` | `rol` | Texto `turista` o `administrador` |
| `fechaCreacionUtc` | `fechaCreacionUtc` | `fecha_creacion_utc` | |

### AtractivoTuristico

| Entity | Firestore | SQLite | Notas |
|---|---|---|---|
| `id` | id del documento | `atractivo.id` | |
| `nombre` | `nombre` | `nombre` | |
| `descripcionHistorica` | `descripcionHistorica` | `descripcion_historica` | |
| `descripcionCultural` | `descripcionCultural` | `descripcion_cultural` | |
| `categoria` | `categoria` | `categoria` | |
| `ubicacion.latitud` | `latitud` | `latitud` | |
| `ubicacion.longitud` | `longitud` | `longitud` | |
| `direccion` | `direccion` | `direccion` | |
| `imagenes[]` | `imagenes` (array de map) | `atractivo_imagen` (una fila por imagen) | `rutaAsset` y `url` en ambos (sin `rutaLocal` ni Storage) |
| `contenidoAr` | `contenidoAr` (map) | `contenido_ar` (JSON) | |
| `textoNarracion` | `textoNarracion` | `texto_narracion` | |
| `etiquetaModelo` | `etiquetaModelo` | `etiqueta_modelo` | `UNIQUE` en SQLite |
| `idioma` | `idioma` | `idioma` | |
| `activo` | `activo` | `activo` (0 o 1) | |
| `version` | `version` | `version` | |
| `fechaActualizacionUtc` | `fechaActualizacionUtc` | `fecha_actualizacion_utc` | Cursor incremental |
| (no es parte de la Entity) | `actualizadoPor` | no se guarda | Auditoría en servidor |
| (no es parte de la Entity) | no existe | `fecha_sincronizacion_utc` | Metadato de caché |

### Reconocimiento

| Entity | Firestore | SQLite | Notas |
|---|---|---|---|
| `id` | id del documento | `reconocimiento.id` | UUID v4 |
| `usuarioId` | `usuarioId` (y ruta) | `usuario_id` | |
| `atractivoId` | `atractivoId` | `atractivo_id` | |
| `etiqueta` | `etiqueta` | `etiqueta` | |
| `confianza` | `confianza` | `confianza` | 0 a 1 |
| `umbralAplicado` | `umbralAplicado` | `umbral_aplicado` | |
| `versionModelo` | `versionModelo` | `version_modelo` | |
| `fechaUtc` | `fechaUtc` | `fecha_utc` | |

### Ruta

| Entity | Firestore (opcional) | SQLite (`ruta_cache`) | Notas |
|---|---|---|---|
| `id` | id del documento | `id` | |
| `usuarioId` | `usuarioId` | `usuario_id` | |
| `atractivoDestinoId` | `atractivoDestinoId` | `atractivo_destino_id` | |
| `origen` | `origenLatitud`, `origenLongitud` | `origen_latitud`, `origen_longitud` | La caché local puede redondear a 3 decimales (privacidad) |
| `destino` | `destinoLatitud`, `destinoLongitud` | se obtiene de `atractivo` por `atractivo_destino_id` | |
| `distanciaMetros` | `distanciaMetros` | `distancia_metros` | |
| `duracionSegundos` | `duracionSegundos` | `duracion_segundos` | |
| `perfil` | `perfil` | `perfil` | `a_pie` o `en_coche` |
| `geometria` | no se guarda | `geometria` (JSON) | Se recalcula bajo demanda |
| `fechaCalculoUtc` | `fechaCalculoUtc` | `fecha_calculo_utc` | |

### Visita

| Entity | Firestore | SQLite | Notas |
|---|---|---|---|
| `id` | id del documento | `visita.id` | UUID v4 |
| `usuarioId` | `usuarioId` (y ruta) | `usuario_id` | |
| `atractivoId` | `atractivoId` | `atractivo_id` | |
| `fechaUtc` | `fechaUtc` | `fecha_utc` | |
| `origen` | `origen` | `origen` | |
| `reconocimientoId` | `reconocimientoId` | `reconocimiento_id` | `SET NULL` si se borra el reconocimiento |

### Favorito

| Entity | Firestore | SQLite | Notas |
|---|---|---|---|
| `usuarioId` | `usuarioId` (y ruta) | `usuario_id` (parte de la PK) | |
| `atractivoId` | `atractivoId` y id del documento | `atractivo_id` (parte de la PK) | Identidad `(usuarioId, atractivoId)` |
| `fechaUtc` | `fechaUtc` | `fecha_utc` | Base de la última escritura gana |

### Operación pendiente (solo SQLite, sin Entity de dominio)

`cola_sincronizacion` es un detalle de `data`: no se expone a `presentation`; `SincronizacionRepository` publica únicamente conteos e ids pendientes. El `payload` contiene la serialización JSON de la entidad (con `fechaUtc` en ISO-8601 UTC) y el `Model` correspondiente la convierte en la escritura de Firestore.
