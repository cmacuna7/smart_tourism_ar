# Smart Tourism AR - Especificación de requisitos

Documentos relacionados: [Diagramas](02-diagramas.md) | [Contratos de servicios](03-contratos-servicios.md) | [Reglas del proyecto](../CLAUDE.md) | ADR: [0001 mapas](adr/0001-mapas-openstreetmap-flutter-map.md), [0002 sqflite](adr/0002-persistencia-local-sqflite.md), [0003 TFLite](adr/0003-reconocimiento-tflite-local.md).

Estado del documento: borrador para revisión. Fuente: enunciado del Proyecto 1 (resumen facilitado) y `CLAUDE.md`. Las cifras de los RNF se miden sobre el dispositivo de referencia definido en la sección 6 (decisión P-02, sección 9).

## 1. Alcance

### 1.1 Dentro del alcance
- App Android (Flutter) para turistas: autenticación, catálogo, reconocimiento de atractivos con cámara (TFLite local), información en AR, narración por voz, mapa, rutas, visitas y favoritos.
- Administración básica de la información turística (rol administrador).
- Soporte offline básico del MVP: catálogo cacheado en SQLite y ficha visible sin conexión; reconocimiento sin red.
- Despliegue como APK firmado con Firebase App Distribution.

### 1.2 Fuera de alcance
- iOS, web y escritorio.
- Reconocimiento de atractivos distintos de los 3 a 5 preseleccionados (el modelo solo conoce sus clases, ADR 0003).
- Reconocimiento mediante servicios de visión en la nube.
- Navegación giro a giro (turn-by-turn) y mapas completamente offline (solo caché de teselas ya vistas por el usuario, sin precarga; enmienda del ADR 0001).
- Multi-idioma (el MVP es solo español, supuesto S-11).
- Pagos, redes sociales, reseñas, notificaciones push.
- Sincronización en segundo plano (WorkManager); en el MVP solo en primer plano (S-13).

### 1.3 Lista de atractivos del MVP
Ciudad: **Quito, Pichincha, Ecuador** (decisión P-01). El modelo TFLite se entrena con estas 5 clases más la clase `ninguno` (ADR 0003). El `atractivoId` coincide con la etiqueta del modelo (ver [03, sección 5.3](03-contratos-servicios.md#53-modelo-tensorflow-lite)).

| # | Atractivo | `atractivoId` y etiqueta | Latitud | Longitud |
|---|---|---|---|---|
| 1 | Basílica del Voto Nacional | `basilica_voto_nacional` | -0.2150 | -78.5075 |
| 2 | Iglesia de la Compañía de Jesús | `iglesia_compania_jesus` | -0.2208 | -78.5137 |
| 3 | Monumento a la Independencia (Plaza Grande) | `monumento_independencia` | -0.2201 | -78.5121 |
| 4 | Virgen del Panecillo | `virgen_panecillo` | -0.2289 | -78.5186 |
| 5 | Monumento a la Mitad del Mundo | `mitad_del_mundo` | -0.0022 | -78.4558 |

Notas para el dataset y el mapa:
- Los atractivos 1 a 4 están en Quito centro (Centro Histórico, Panecillo); el atractivo 5 está a unos 24 km al norte. Hay dos zonas de mapa, y la caché de teselas se llena solo con lo que el usuario visualiza.
- Para reducir falsos positivos, la clase `ninguno` debe incluir escenas del entorno y edificios parecidos que no son atractivos del MVP (otras iglesias del Centro Histórico, el Palacio de Carondelet y otras vistas de la Plaza Grande, calles, interiores y personas).
- Cada atractivo necesita de 100 a 200 fotos de entrenamiento (ángulos, luz y distancias distintos) y al menos 30 de validación distintas (RNF-17). El dataset, las métricas de validación y la `versionModelo` se documentan en `docs/` antes de embeber el modelo (CLAUDE.md sección 8).

## 2. Actores y permisos

| Actor | Descripción | Puede | No puede |
|---|---|---|---|
| Visitante no autenticado | Usuario sin sesión | Ver pantallas de registro e inicio de sesión | Acceder a cualquier otra ruta o dato (deny-by-default) |
| Turista | `Usuario` con `rol = turista` | Leer catálogo; reconocer; ver AR/voz/mapa/rutas; crear, leer y borrar sus propias `Visita`, `Favorito` y `Reconocimiento` | Leer datos de otros usuarios; modificar el catálogo; cambiar su propio `rol` |
| Administrador | `Usuario` con `rol = administrador` | Todo lo del turista; crear, editar y desactivar `AtractivoTuristico`; gestionar las imágenes del catálogo (assets o URL https) | Leer `Visita`, `Favorito` o `Reconocimiento` de otros usuarios; borrar físicamente atractivos (baja lógica) |
| Firebase (sistema) | Auth y Firestore con reglas (plan Spark, sin Storage) | Aplicar la autorización en servidor | - |

Matriz de permisos por recurso (detalle de reglas en [03, sección 3](03-contratos-servicios.md#3-esquemas-de-cloud-firestore-e-índices)):

| Recurso | Sin sesión | Turista | Administrador |
|---|---|---|---|
| `usuarios/{uid}` | Ninguno | Leer y crear el propio (rol fijo `turista`); actualizar el propio sin tocar `rol` | Igual que turista (cambio de rol solo por consola) |
| `atractivos/{id}` | Ninguno | Leer | Leer, crear, actualizar (baja lógica) |
| `usuarios/{uid}/visitas` | Ninguno | CRUD propio (sin editar) | Solo el propio |
| `usuarios/{uid}/favoritos` | Ninguno | Crear, leer y borrar el propio | Solo el propio |
| `usuarios/{uid}/reconocimientos` | Ninguno | Crear, leer y borrar el propio | Solo el propio |

## 3. Datos personales tratados

| Dato | Entidad | Finalidad | Dónde se guarda | Minimización |
|---|---|---|---|---|
| Correo electrónico | `Usuario` | Autenticación | Firebase Auth y `usuarios/{uid}` | No se cachea en SQLite; no se escribe en logs |
| Nombre para mostrar | `Usuario` | Personalización | Firestore y SQLite (`usuario`) | Opcional si el equipo lo decide |
| UID | Todas | Aislamiento de datos | Firestore y SQLite | Identificador opaco |
| Historial de visitas y favoritos | `Visita`, `Favorito` | Funcionalidad RF-08 | Firestore (subcolecciones del usuario) y SQLite | El usuario puede borrarlos |
| Reconocimientos (atractivo, confianza, versión de modelo, fecha) | `Reconocimiento` | Trazabilidad del modelo | Firestore y SQLite | Solo reconocimientos positivos (S-02) |
| Imágenes de la cámara | - | Inferencia | **No se guardan ni se envían**; se procesan en memoria | Cumple ADR 0003 |
| Ubicación del usuario | `Ruta` (origen) | Rutas y distancias | Memoria; el origen exacto se envía a OSRM solo al calcular una ruta; no se guarda en Firestore ni en logs | La caché `ruta_cache` guarda origen redondeado a 3 decimales (propuesta) |

Reglas: tokens, correos y coordenadas exactas no se registran en logs; fechas siempre en UTC (CLAUDE.md sección 11).

## 4. Convenciones

- Identificadores estables: `RF-nn`, `RNF-nn`, escenarios `RF-nn-Enn`, pruebas `TC-nnn`.
- Prioridad: **MVP** (necesario para el flujo mínimo: login → catálogo → cámara/reconocimiento → ficha con AR y voz → ruta → registrar visita/favorito) o **Posterior**.
- Gherkin con palabras clave literales Given/When/Then/And; el texto de los pasos va en español.
- Nombres de entidades y campos idénticos a [03](03-contratos-servicios.md): `Usuario`, `AtractivoTuristico`, `Reconocimiento`, `Ruta`, `Visita`, `Favorito`.

## 5. Requisitos funcionales

### RF-01 Registro y autenticación de turistas
- **Prioridad:** MVP
- **Descripción:** El turista puede registrarse con correo y contraseña, iniciar y cerrar sesión (Firebase Auth). La sesión persiste entre ejecuciones. Las rutas protegidas se deniegan por defecto con redirección a login (GoRouter). Recuperación de contraseña: Posterior.
- **Validaciones:** correo con formato válido; contraseña de al menos 8 caracteres (propuesta); nombre de 1 a 80 caracteres.
- **Modelo de datos:** `Usuario` (ver [03](03-contratos-servicios.md#2-entities-del-dominio)).

```gherkin
Feature: RF-01 Registro y autenticación de turistas

  Scenario: RF-01-E01 Registro exitoso
    Given un visitante sin sesión con conexión a internet
    When registra un nombre, un correo no registrado y una contraseña válida
    Then se crea la cuenta en Firebase Auth con rol "turista"
    And se crea el documento usuarios/{uid}
    And la app navega al catálogo con la sesión iniciada

  Scenario: RF-01-E02 Correo ya registrado
    Given un correo que ya tiene cuenta
    When el visitante intenta registrarse con ese correo
    Then la app muestra "Ya existe una cuenta con ese correo"
    And no se crea ningún usuario nuevo

  Scenario: RF-01-E03 Datos de registro inválidos
    Given el formulario de registro
    When el visitante envía un correo sin formato válido o una contraseña de menos de 8 caracteres
    Then la app muestra el error junto al campo inválido
    And no se realiza ninguna llamada a Firebase

  Scenario: RF-01-E04 Inicio de sesión exitoso
    Given un turista registrado con conexión a internet
    When inicia sesión con su correo y su contraseña correctos
    Then la app navega al catálogo
    And se guarda la sesión para próximas ejecuciones

  Scenario: RF-01-E05 Credenciales inválidas
    Given un turista registrado
    When inicia sesión con una contraseña incorrecta o un correo inexistente
    Then la app muestra el mismo mensaje genérico "Correo o contraseña incorrectos"
    And no revela si el correo existe

  Scenario: RF-01-E06 Inicio de sesión sin conexión
    Given un dispositivo sin conexión y sin sesión previa
    When el visitante intenta iniciar sesión
    Then la app muestra "Necesitas conexión para iniciar sesión por primera vez"
    And la app no falla ni se cierra

  Scenario: RF-01-E07 Sesión previa sin conexión
    Given un turista con sesión previa y catálogo en caché
    And el dispositivo no tiene conexión
    When abre la app
    Then entra directamente al catálogo cacheado

  Scenario: RF-01-E08 Ruta protegida sin sesión
    Given un visitante sin sesión
    When intenta abrir la ruta del catálogo o de la cámara
    Then es redirigido a la pantalla de inicio de sesión

  Scenario: RF-01-E09 Cierre de sesión
    Given un turista con sesión iniciada
    When pulsa "Cerrar sesión"
    Then la sesión de Firebase Auth termina
    And se eliminan de SQLite los datos locales del usuario (visita, favorito, reconocimiento, cola)
    And la app navega a la pantalla de inicio de sesión
```
Nota E09: el tratamiento de operaciones pendientes al cerrar sesión está en la pregunta P-05.

### RF-02 Catálogo de atractivos turísticos
- **Prioridad:** MVP (filtro por categoría: Posterior)
- **Descripción:** Listado y ficha de `AtractivoTuristico` con política offline-first: SQLite es la fuente local, Firestore la remota; el repositorio refresca la caché. Búsqueda por texto sobre el nombre.

```gherkin
Feature: RF-02 Catálogo de atractivos turísticos

  Scenario: RF-02-E01 Listado con conexión refresca la caché
    Given un turista autenticado con conexión y catálogo en caché
    When abre el catálogo
    Then ve de inmediato los atractivos de SQLite
    And la app consulta Firestore los cambios posteriores a la última sincronización
    And actualiza SQLite y la lista con los cambios

  Scenario: RF-02-E02 Listado sin conexión usa la caché
    Given un turista autenticado sin conexión y con catálogo en caché
    When abre el catálogo
    Then ve la lista completa desde SQLite
    And no se muestra ningún error bloqueante

  Scenario: RF-02-E03 Primera ejecución sin conexión y sin caché
    Given un turista autenticado sin conexión y con la caché vacía
    When abre el catálogo
    Then la app muestra "Conéctate para descargar el catálogo por primera vez"
    And ofrece un botón "Reintentar"

  Scenario: RF-02-E04 Ficha sin conexión
    Given un atractivo presente en la caché y el dispositivo sin conexión
    When el turista abre su ficha
    Then ve nombre, descripción histórica, descripción cultural, ubicación y texto de narración
    And la ficha se muestra en menos de 500 ms

  Scenario: RF-02-E05 Búsqueda por nombre
    Given un catálogo con atractivos cargado
    When el turista escribe un texto en el buscador
    Then la lista muestra solo los atractivos cuyo nombre contiene el texto, sin distinguir mayúsculas
    And si no hay coincidencias muestra "Sin resultados"

  Scenario: RF-02-E06 Atractivo dado de baja
    Given un atractivo en la caché local
    And un administrador lo desactivó en Firestore (activo = false)
    When la app refresca el catálogo con conexión
    Then el atractivo deja de aparecer en el listado

  Scenario: RF-02-E07 Refresco remoto falla por timeout
    Given un turista con catálogo en caché y conexión inestable
    When el refresco remoto supera el timeout
    Then la app conserva la caché y muestra "No se pudo actualizar, mostrando datos guardados"
```

### RF-03 Reconocimiento de lugares mediante imágenes
- **Prioridad:** MVP
- **Descripción:** La cámara alimenta un modelo TFLite local (ADR 0003) que clasifica fotogramas en una de las clases de atractivo o en "ninguno". Un resultado es **reconocido** si la etiqueta no es "ninguno", la confianza supera el umbral configurable (propuesta 0.80) y se mantiene durante N fotogramas consecutivos (propuesta N=3). Cada reconocimiento positivo se registra como `Reconocimiento` con `versionModelo`. La inferencia no bloquea el hilo de UI. Funciona sin conexión.

```gherkin
Feature: RF-03 Reconocimiento de lugares mediante imágenes

  Scenario: RF-03-E01 Reconocimiento sobre el umbral
    Given la cámara activa apuntando a un atractivo entrenado
    When el modelo devuelve la etiqueta de ese atractivo con confianza mayor o igual al umbral
    Then la app identifica el AtractivoTuristico asociado a la etiqueta
    And registra un Reconocimiento con atractivoId, confianza, versionModelo y fechaUtc
    And navega a la ficha con AR y narración disponibles

  Scenario: RF-03-E02 Confianza bajo el umbral
    Given la cámara activa
    When la mejor confianza del modelo es menor que el umbral
    Then la app muestra "No se reconoce ningún atractivo, acércate o cambia el ángulo"
    And no se registra ningún Reconocimiento

  Scenario: RF-03-E03 Clase ninguno
    Given la cámara apuntando a un objeto que no es un atractivo
    When el modelo devuelve la clase "ninguno" con cualquier confianza
    Then la app muestra el estado "No reconocido"
    And no se registra ningún Reconocimiento

  Scenario: RF-03-E04 Permiso de cámara denegado
    Given que el usuario abre la pantalla de reconocimiento sin permiso de cámara
    When deniega el permiso tras la explicación previa
    Then la app explica para qué se necesita la cámara
    And ofrece "Reintentar" y "Elegir del catálogo"

  Scenario: RF-03-E05 Permiso denegado permanentemente
    Given que el usuario marcó "no volver a preguntar"
    When abre la pantalla de reconocimiento
    Then la app ofrece abrir los ajustes del sistema
    And ofrece "Elegir del catálogo" como alternativa

  Scenario: RF-03-E06 Modelo no disponible
    Given que el asset del modelo TFLite no se puede cargar
    When el usuario abre la pantalla de reconocimiento
    Then la app muestra un error recuperable "El reconocimiento no está disponible"
    And ofrece "Elegir del catálogo"
    And la app no se cierra

  Scenario: RF-03-E07 Reconocimiento sin conexión
    Given un dispositivo sin conexión y catálogo en caché
    When el usuario apunta la cámara a un atractivo entrenado
    Then el atractivo se reconoce y se muestra su ficha desde SQLite
    And el Reconocimiento queda en la cola de sincronización

  Scenario: RF-03-E08 Estabilidad por fotogramas consecutivos
    Given la cámara activa
    When un solo fotograma supera el umbral pero los siguientes devuelven otra etiqueta
    Then la app no declara el atractivo como reconocido

  Scenario: RF-03-E09 Liberación de la cámara al salir
    Given la pantalla de reconocimiento con la cámara activa
    When el usuario sale de la pantalla o la app pasa a segundo plano
    Then la cámara se libera y el reconocedor deja de recibir fotogramas
```

### RF-04 Visualización de información mediante realidad aumentada
- **Prioridad:** MVP
- **Descripción:** Tras un reconocimiento (o al abrir una ficha), la app muestra información contextual (`contenidoAr`: título y datos clave; modelo 3D: Posterior) sobre la escena con ARCore. Si el dispositivo no soporta ARCore se ofrece la ficha sin AR (CLAUDE.md sección 10). La sesión AR se libera al salir.

```gherkin
Feature: RF-04 Información mediante realidad aumentada

  Scenario: RF-04-E01 AR disponible muestra el panel contextual
    Given un dispositivo compatible con ARCore y un atractivo reconocido
    When se abre la vista AR
    Then la app muestra el panel con el título y los datos clave del contenidoAr anclado en la escena

  Scenario: RF-04-E02 Dispositivo sin soporte de ARCore
    Given un dispositivo no compatible con ARCore
    When el usuario intenta abrir la vista AR
    Then la app muestra "Tu dispositivo no admite realidad aumentada"
    And presenta la ficha sin AR con la misma información

  Scenario: RF-04-E03 ARCore requiere instalación o actualización
    Given un dispositivo compatible pero sin Google Play Services for AR actualizado
    When el usuario abre la vista AR
    Then la app solicita instalar o actualizar el servicio
    And si el usuario rechaza, muestra la ficha sin AR

  Scenario: RF-04-E04 Pérdida de seguimiento
    Given una sesión AR activa
    When ARCore pierde el seguimiento
    Then la app oculta el contenido anclado y muestra "Mueve lentamente el dispositivo"
    And lo vuelve a mostrar cuando se recupera el seguimiento

  Scenario: RF-04-E05 Atractivo sin contenido AR
    Given un atractivo cuyo contenidoAr es nulo
    When se abre la vista AR
    Then el panel muestra el nombre y un resumen de la descripción histórica

  Scenario: RF-04-E06 Liberación de la sesión AR al salir
    Given una sesión AR activa
    When el usuario sale de la pantalla
    Then la sesión AR y la cámara se liberan
```

### RF-05 Narración de información histórica mediante voz
- **Prioridad:** MVP
- **Descripción:** Lectura en voz alta del `textoNarracion` con `flutter_tts` (motor del dispositivo). Controles reproducir, pausar y detener. El texto siempre es visible como alternativa.

```gherkin
Feature: RF-05 Narración mediante voz

  Scenario: RF-05-E01 Reproducir narración
    Given la ficha de un atractivo con textoNarracion
    When el usuario pulsa "Escuchar"
    Then la app lee el textoNarracion en español
    And el botón cambia a "Pausar"

  Scenario: RF-05-E02 Pausar y detener
    Given una narración en curso
    When el usuario pulsa "Pausar" y luego "Detener"
    Then la narración se interrumpe y el estado vuelve a "inactivo"

  Scenario: RF-05-E03 Voz o idioma no disponible
    Given un dispositivo sin voz instalada para español
    When el usuario pulsa "Escuchar"
    Then la app muestra "No hay voz en español instalada en este dispositivo"
    And el texto sigue visible

  Scenario: RF-05-E04 Texto de narración vacío
    Given un atractivo con textoNarracion vacío
    When se muestra la ficha
    Then el botón "Escuchar" está deshabilitado con una explicación accesible

  Scenario: RF-05-E05 Detener al salir de la pantalla
    Given una narración en curso
    When el usuario sale de la pantalla
    Then la narración se detiene y se liberan los recursos del motor

  Scenario: RF-05-E06 Narración sin conexión
    Given un atractivo en caché y el dispositivo sin conexión
    When el usuario pulsa "Escuchar"
    Then la narración se reproduce si el motor del dispositivo tiene voz local
    And si no la tiene, se muestra el mensaje de voz no disponible
```

### RF-06 Geolocalización de atractivos turísticos
- **Prioridad:** MVP (atractivos cercanos ordenados: Posterior)
- **Descripción:** Mapa `flutter_map` con teselas OpenStreetMap (ADR 0001), marcadores de los atractivos y posición del usuario (GPS) si concede el permiso, solicitado en el momento de uso. Los sensores se abstraen tras contratos. Atribución de OpenStreetMap visible.

```gherkin
Feature: RF-06 Geolocalización de atractivos turísticos

  Scenario: RF-06-E01 Mapa con marcadores
    Given un catálogo cargado
    When el usuario abre el mapa
    Then se muestra un marcador por cada atractivo activo en su ubicación
    And la atribución de OpenStreetMap es visible

  Scenario: RF-06-E02 Permiso de ubicación concedido
    Given que el usuario abre el mapa
    When concede el permiso de ubicación tras la explicación previa
    Then se muestra su posición y la distancia a cada atractivo seleccionado

  Scenario: RF-06-E03 Permiso de ubicación denegado
    Given que el usuario deniega el permiso de ubicación
    When el mapa se muestra
    Then los marcadores de atractivos siguen visibles
    And se informa que sin ubicación no se pueden calcular distancias ni rutas

  Scenario: RF-06-E04 GPS desactivado
    Given el servicio de ubicación del dispositivo desactivado
    When el usuario pide ver su posición
    Then la app solicita activar la ubicación y, si no lo hace, mantiene el mapa sin posición

  Scenario: RF-06-E05 Atractivos cercanos ordenados por distancia
    Given la ubicación del usuario conocida
    When abre "Cerca de mí"
    Then ve los atractivos ordenados por distancia ascendente dentro del radio configurado

  Scenario: RF-06-E06 Mapa sin conexión
    Given un dispositivo sin conexión y teselas de la zona en caché
    When el usuario abre el mapa
    Then se muestran las teselas en caché y los marcadores
    And las zonas sin caché muestran un fondo neutro con aviso "Mapa parcial sin conexión"

  Scenario: RF-06-E07 Liberación de sensores al salir
    Given la suscripción de ubicación activa
    When el usuario sale de la pantalla del mapa
    Then la suscripción a ubicación se cancela
    And se cancela la suscripción al magnetómetro

  Scenario: RF-06-E08 Indicador de rumbo hacia el atractivo
    Given la ubicación del usuario conocida y el magnetómetro disponible
    When el usuario ve el mapa o la ficha de un atractivo
    Then ve un indicador que apunta hacia el atractivo según la orientación del dispositivo
    And si el magnetómetro no está disponible, el indicador no se muestra y el resto de la pantalla funciona
```

### RF-07 Generación de rutas hacia los lugares identificados
- **Prioridad:** MVP
- **Descripción:** Desde la ficha o el mapa, el usuario solicita una `Ruta` desde su ubicación hasta el atractivo usando OSRM (ADR 0001, contrato en [03, sección 5.1](03-contratos-servicios.md#51-osrm-rutas)). Muestra polilínea, distancia y duración. Requiere conexión; sin ella degrada con mensaje claro.

```gherkin
Feature: RF-07 Generación de rutas

  Scenario: RF-07-E01 Ruta calculada
    Given la ubicación del usuario disponible y conexión a internet
    When solicita la ruta a un atractivo
    Then la app dibuja la ruta en el mapa
    And muestra la distancia en kilómetros y la duración estimada en minutos

  Scenario: RF-07-E02 Ubicación del usuario no disponible
    Given que no hay permiso o señal de ubicación
    When solicita la ruta
    Then la app pide activar la ubicación o permite elegir un origen manual solo si el equipo lo aprueba (P-11)
    And no llama al servicio de rutas

  Scenario: RF-07-E03 Sin conexión
    Given un dispositivo sin conexión
    When solicita la ruta
    Then la app muestra "Las rutas necesitan conexión a internet"
    And si existe una ruta cacheada al mismo destino la muestra marcada como "guardada, puede estar desactualizada"

  Scenario: RF-07-E04 Servicio de rutas con timeout o error 5xx
    Given el servicio OSRM lento o caído
    When excede el timeout o responde 5xx
    Then la app reintenta una vez con espera de 1 segundo
    And si falla, muestra "No se pudo calcular la ruta, intenta de nuevo"

  Scenario: RF-07-E05 Sin ruta posible
    Given dos puntos sin camino entre ellos
    When OSRM responde con código "NoRoute"
    Then la app muestra "No hay una ruta disponible hacia este lugar"

  Scenario: RF-07-E06 Límite de uso excedido
    Given que el servicio responde HTTP 429
    When la app recibe esa respuesta
    Then no reintenta de inmediato
    And muestra "Demasiadas solicitudes, espera unos segundos"
```

### RF-08 Registro de lugares visitados y favoritos
- **Prioridad:** MVP
- **Descripción:** El usuario marca un atractivo como visitado (acción explícita desde la ficha, supuesto S-03) y como favorito, y consulta ambos listados. Escritura local primero (SQLite) con cola de sincronización hacia Firestore; reintentos con backoff. `Visita` es solo de inserción; `Favorito` se identifica por (usuario, atractivo).

```gherkin
Feature: RF-08 Visitas y favoritos

  Scenario: RF-08-E01 Marcar visita con conexión
    Given un turista con conexión viendo la ficha de un atractivo
    When pulsa "Marcar como visitado"
    Then se crea una Visita con fechaUtc, atractivoId y usuarioId
    And se guarda en SQLite y en Firestore

  Scenario: RF-08-E02 Marcar visita sin conexión
    Given un turista sin conexión
    When pulsa "Marcar como visitado"
    Then la Visita se guarda en SQLite con una entrada en cola_sincronizacion
    And la UI muestra la visita con el indicador "Pendiente de sincronizar"

  Scenario: RF-08-E03 Sincronización al recuperar conexión
    Given operaciones pendientes en la cola
    When el dispositivo recupera la conexión
    Then las operaciones se envían a Firestore en orden de creación
    And las entradas sincronizadas se eliminan de la cola
    And el indicador de pendiente desaparece

  Scenario: RF-08-E04 Visita duplicada en ventana de 24 horas
    Given una Visita del mismo usuario al mismo atractivo registrada hace menos de 24 horas
    When el usuario intenta marcarlo visitado de nuevo
    Then la app no crea una segunda Visita
    And informa "Ya registraste este lugar hoy"

  Scenario: RF-08-E05 Marcar favorito
    Given un atractivo que no es favorito
    When el usuario pulsa el corazón
    Then se crea un Favorito (usuarioId, atractivoId, fechaUtc)
    And el atractivo aparece en la lista de favoritos

  Scenario: RF-08-E06 Quitar favorito
    Given un atractivo marcado como favorito
    When el usuario vuelve a pulsar el corazón
    Then el Favorito se elimina local y remotamente (o queda en cola si no hay conexión)

  Scenario: RF-08-E07 Conflicto de favorito entre dispositivos
    Given un Favorito eliminado sin conexión en el dispositivo A
    And el mismo atractivo marcado de nuevo en el dispositivo B con una fechaUtc posterior
    When el dispositivo A sincroniza
    Then prevalece la operación con la fechaUtc más reciente
    And el estado local de A se actualiza al estado remoto resultante

  Scenario: RF-08-E08 Historial paginado
    Given un usuario con más de 20 visitas
    When abre el historial
    Then ve las 20 más recientes ordenadas por fechaUtc descendente
    And al llegar al final se cargan las siguientes 20

  Scenario: RF-08-E09 Aislamiento entre usuarios
    Given dos usuarios A y B con visitas
    When A intenta leer usuarios/B/visitas directamente en Firestore
    Then las reglas de seguridad deniegan la operación

  Scenario: RF-08-E10 Operación fallida tras agotar reintentos
    Given una operación pendiente que falla con error recuperable
    When se agotan los 8 intentos con backoff
    Then la entrada pasa a estado "fallida"
    And la UI ofrece "Reintentar" sin perder el dato local
```

### RF-09 Administración de información turística
- **Prioridad:** Posterior para la pantalla de administración. En el MVP el catálogo se siembra por consola o script y las reglas de servidor (esta sección) se verifican igualmente (S-14, pregunta P-07).
- **Descripción:** El administrador crea, edita y desactiva (baja lógica) `AtractivoTuristico` y gestiona las imágenes del catálogo (URL https; sin Firebase Storage). La autorización se valida en servidor (reglas de Firestore), no solo en la UI. Edición con control de concurrencia optimista mediante `version`. Requiere conexión.

```gherkin
Feature: RF-09 Administración de información turística

  Scenario: RF-09-E01 Administrador crea un atractivo
    Given un usuario con rol "administrador" y conexión
    When completa el formulario con datos válidos y lo guarda
    Then se crea el AtractivoTuristico con version 1 y fechaActualizacionUtc
    And aparece en el catálogo de los turistas tras su siguiente refresco

  Scenario: RF-09-E02 Administrador edita un atractivo
    Given un atractivo existente con version n
    When el administrador guarda cambios válidos
    Then el documento se actualiza con version n+1 y nueva fechaActualizacionUtc

  Scenario: RF-09-E03 Administrador desactiva un atractivo
    Given un atractivo activo
    When el administrador lo desactiva
    Then activo pasa a false y el documento no se borra
    And deja de mostrarse a los turistas tras sincronizar

  Scenario: RF-09-E04 Turista intenta editar
    Given un usuario con rol "turista"
    When intenta crear o modificar un atractivo, incluso manipulando el cliente
    Then Firestore responde permission-denied
    And la app muestra "No tienes permisos para esta acción"
    And la opción de administración no aparece en su interfaz

  Scenario: RF-09-E05 Validación de campos
    Given el formulario de atractivo
    When el administrador ingresa latitud fuera de [-90, 90], longitud fuera de [-180, 180] o nombre vacío
    Then la app muestra el error por campo y no envía la solicitud
    And las reglas de Firestore también rechazan esos valores

  Scenario: RF-09-E06 URL de imagen inválida
    Given que el administrador introduce una URL de imagen que no empieza por https://
    When intenta guardar el atractivo
    Then la app rechaza el guardado
    And muestra el motivo

  Scenario: RF-09-E07 Conflicto de versión
    Given dos administradores editando el mismo atractivo con version n
    When el segundo guarda tras el primero
    Then la operación se rechaza por versión desactualizada
    And la app informa "El atractivo cambió, recarga y vuelve a intentar"

  Scenario: RF-09-E08 Administración sin conexión
    Given un administrador sin conexión
    When intenta guardar un atractivo
    Then la app informa que la administración requiere conexión
    And no encola la edición
```

## 6. Requisitos no funcionales

**Dispositivo de referencia** (decisión P-02): Xiaomi Redmi K50 Gaming, Android con soporte oficial de ARCore, Snapdragon 8 Gen 1, cámara, GPS, giroscopio y magnetómetro. Todas las mediciones de este apartado se hacen en este dispositivo, en modo profile o release. Los umbrales de latencia de inferencia (RNF-01) y de fluidez de la vista AR (RNF-22) los fijó el equipo; el resto de los umbrales se verifican en el mismo dispositivo.

| ID | Categoría | Requisito | Métrica | Umbral | Método de verificación |
|---|---|---|---|---|---|
| RNF-01 | Rendimiento | Latencia de inferencia TFLite | Tiempo de preprocesado + inferencia por fotograma, percentil 95 | p95 < 300 ms | Benchmark con `Stopwatch` sobre 200 fotogramas en el dispositivo de referencia en modo profile; log de resultados |
| RNF-02 | Rendimiento | Latencia hasta la ficha | Tiempo desde que el atractivo queda estable frente a la cámara hasta ficha visible | p95 ≤ 2 s (con N=3 fotogramas) | Prueba manual cronometrada, 20 repeticiones por atractivo; online y offline |
| RNF-03 | Rendimiento | Fluidez de cámara y UI durante inferencia | FPS del preview; bloqueos del hilo de UI | Preview ≥ 30 fps; ningún bloqueo de UI > 100 ms; análisis limitado a 2-5 fps | Flutter DevTools (timeline) en modo profile |
| RNF-04 | Rendimiento | Uso de recursos en reconocimiento | Memoria pico y batería | Memoria pico ≤ 400 MB; descarga de batería ≤ 10 % en 10 min de uso continuo | DevTools Memory; `adb shell dumpsys batterystats` |
| RNF-05 | Tamaño | Tamaño del APK release | MB del APK firmado | Universal ≤ 80 MB, o APK `arm64-v8a` ≤ 80 MB si se distribuye solo arm64 (Q-07); modelo `.tflite` ≤ 10 MB | `flutter build apk --release` y `--analyze-size` |
| RNF-06 | Rendimiento | Arranque en frío | Tiempo hasta primera pantalla interactiva | p90 ≤ 3 s (10 ejecuciones) | `flutter run --profile --trace-startup` o `adb shell am start -W` |
| RNF-07 | Offline | Catálogo y ficha sin conexión | Disponibilidad tras una sincronización previa; tiempo de apertura de ficha | 100 % de atractivos del MVP accesibles; ficha en ≤ 500 ms con 50 atractivos | Prueba de integración con modo avión; prueba unitaria de datasource local |
| RNF-08 | Offline | Sincronización de pendientes | Tiempo hasta sincronizar tras recuperar conexión (app en primer plano); pérdida de operaciones | ≤ 60 s; 0 operaciones perdidas; backoff exponencial base 2 s, factor 2, tope 300 s, jitter, máx. 8 intentos | Pruebas unitarias del sincronizador con reloj simulado; prueba de integración |
| RNF-09 | Seguridad | Reglas de Firestore | Casos de prueba de reglas aprobados | 100 % de los casos de [03, sección 3.3](03-contratos-servicios.md#33-reglas-de-seguridad-propuestas): denegado por defecto, aislamiento entre usuarios, admin, validación de campos | Pruebas con Firebase Emulator Suite y `@firebase/rules-unit-testing` |
| RNF-10 | Seguridad | Secretos y transporte | Hallazgos de secretos en el repo; tráfico en claro | 0 secretos versionados; 0 conexiones HTTP en claro (`usesCleartextTraffic=false`) | Escaneo con gitleaks (o equivalente) en CI; revisión del manifiesto |
| RNF-11 | Privacidad | Minimización y logs | Imágenes persistidas; datos personales en logs; borrado | 0 imágenes de cámara persistidas o enviadas; 0 correos, tokens o coordenadas exactas en logs; el usuario puede borrar sus visitas y favoritos | Revisión de código, pruebas del logger, inspección del almacenamiento de la app con `adb` |
| RNF-12 | Accesibilidad | Interfaz accesible | Áreas táctiles, contraste, etiquetas | Áreas táctiles ≥ 48 dp; contraste ≥ 4.5:1 (texto); `Semantics` en 100 % de los controles del flujo AR; texto escalable hasta 130 % sin recortes | Pruebas de widgets con `meetsGuideline`; Accessibility Scanner de Android |
| RNF-13 | Compatibilidad | Plataforma | minSdk y dispositivos probados | Android 7.0 (API 24) o superior; probado en al menos 2 dispositivos físicos: uno con ARCore y uno sin ARCore | Matriz de pruebas manuales |
| RNF-14 | Robustez | Degradación controlada | Cierres inesperados en la matriz de degradación | 0 cierres en los casos: sin red, sin ARCore, permisos denegados, GPS apagado, modelo no cargable | Pruebas manuales y de integración de los escenarios de error |
| RNF-15 | Calidad | Cobertura de pruebas | Cobertura de líneas | domain ≥ 90 %; repositorios y datasources ≥ 80 %; ViewModels ≥ 80 %; global ≥ 70 % | `flutter test --coverage` y reporte lcov |
| RNF-16 | Mantenibilidad | Arquitectura y estilo | Imports prohibidos en `domain`; avisos del analizador; formato | 0 imports de `flutter`, `firebase_*`, `sqflite`, `dio` en `domain`; `flutter analyze` sin errores ni avisos; `dart format` sin cambios; funciones ≤ 30 líneas | Prueba de arquitectura (análisis de imports) y CI |
| RNF-17 | Calidad de IA | Precisión del reconocimiento | Exactitud top-1 y falsos positivos | Exactitud ≥ 90 % en conjunto de validación (mínimo 30 imágenes por atractivo no usadas en entrenamiento); falsos positivos sobre "ninguno" (≥ 30 imágenes) ≤ 5 % | Evaluación del modelo documentada en `docs/` antes de embeberlo |
| RNF-18 | Integraciones | Timeouts y latencia de rutas | Timeouts configurados; latencia de ruta | connect 5 s, send 5 s, receive 10 s en todo cliente Dio; ruta p95 ≤ 3 s en línea | Pruebas unitarias con Dio simulado; medición manual |
| RNF-19 | Integridad | Datos locales y fechas | Restricciones y migraciones; fechas UTC | `PRIMARY KEY`, `UNIQUE`, `FOREIGN KEY`, `CHECK` presentes según [03, sección 4](03-contratos-servicios.md#4-esquema-sqlite-sqflite); migración n-1 a n sin pérdida de datos de usuario; 100 % de fechas persistidas en UTC (sufijo Z) | Pruebas con `sqflite_common_ffi`; pruebas de mapeo de fechas |
| RNF-20 | Uso responsable | Políticas de OSM y OSRM | User-Agent; ritmo de peticiones; descarga masiva | User-Agent identificable en todas las peticiones; ≤ 1 petición/s a OSRM; 0 descargas masivas de teselas; atribución visible | Revisión de configuración; prueba unitaria del interceptor; inspección visual |
| RNF-21 | Despliegue | Entrega reproducible | APK firmado y distribuido; lockfile | APK release firmado verificable; `pubspec.lock` versionado; distribución exitosa en Firebase App Distribution | `apksigner verify`; revisión de CI; instalación desde App Distribution |
| RNF-22 | Rendimiento | Fluidez de la vista AR | FPS de la vista AR con el panel anclado y la narración activa | ≥ 30 fps sostenidos durante 60 s; sin bloqueos del hilo de UI > 100 ms | Flutter DevTools (timeline) y Perfetto en modo profile, 10 repeticiones por atractivo |

## 7. Trazabilidad requisito a prueba

Convención de IDs: `TC-0nn` para escenarios funcionales (agrupados por RF: 001-009 RF-01, 010-016 RF-02, 020-028 RF-03, 030-035 RF-04, 040-045 RF-05, 050-057 RF-06, 060-065 RF-07, 070-079 RF-08, 080-087 RF-09). `TC-1nn` para RNF (el número coincide con el RNF: RNF-07 corresponde a TC-107). Los nombres de capas siguen [02, componentes](02-diagramas.md#5-diagrama-de-componentes).

| RF/RNF | Escenario | Tipo de prueba | Capa o componente probado | ID de prueba |
|---|---|---|---|---|
| RF-01 | RF-01-E01 Registro exitoso | Unitaria | domain: `RegistrarTurista`; data: `AuthRepositoryImpl` (Auth y Firestore simulados) | TC-001 |
| RF-01 | RF-01-E02 Correo ya registrado | Unitaria | data: `AuthRepositoryImpl` (mapeo a `UsuarioYaExisteFailure`) | TC-002 |
| RF-01 | RF-01-E03 Datos inválidos | Widget | presentation: `RegistroPage` + `AuthViewModel` y validadores de domain | TC-003 |
| RF-01 | RF-01-E04 Inicio de sesión exitoso | Integración | flujo login a catálogo (Auth en emulador) | TC-004 |
| RF-01 | RF-01-E05 Credenciales inválidas | Unitaria | data: `AuthRepositoryImpl` (`CredencialesInvalidasFailure` genérico) | TC-005 |
| RF-01 | RF-01-E06 Login sin conexión | Unitaria | domain: `IniciarSesion` + data (`SinConexionFailure`) | TC-006 |
| RF-01 | RF-01-E07 Sesión previa sin conexión | Integración | `app/` redirect + `AuthRepositoryImpl` + SQLite | TC-007 |
| RF-01 | RF-01-E08 Ruta protegida sin sesión | Widget | `app/`: GoRouter `redirect` | TC-008 |
| RF-01 | RF-01-E09 Cierre de sesión | Unitaria | domain: `CerrarSesion`; data: limpieza de datasource local | TC-009 |
| RF-02 | RF-02-E01 Listado con conexión | Unitaria | data: `AtractivoRepositoryImpl` (local + remoto simulados) | TC-010 |
| RF-02 | RF-02-E02 Listado sin conexión | Unitaria | data: `AtractivoRepositoryImpl` | TC-011 |
| RF-02 | RF-02-E03 Primera ejecución sin caché | Widget | presentation: `CatalogoPage` estado vacío | TC-012 |
| RF-02 | RF-02-E04 Ficha sin conexión | Integración | catálogo a ficha en modo avión | TC-013 |
| RF-02 | RF-02-E05 Búsqueda por nombre | Unitaria | domain: `ObtenerCatalogo` con filtro; ViewModel | TC-014 |
| RF-02 | RF-02-E06 Atractivo dado de baja | Unitaria | data: sincronización incremental de `AtractivoRepositoryImpl` | TC-015 |
| RF-02 | RF-02-E07 Refresco con timeout | Unitaria | data: `AtractivoRepositoryImpl` (conserva caché) | TC-016 |
| RF-03 | RF-03-E01 Reconocimiento sobre umbral | Unitaria | domain: `ReconocerAtractivo` con `ReconocedorImagenes` simulado | TC-020 |
| RF-03 | RF-03-E02 Confianza bajo umbral | Unitaria | domain: `ReconocerAtractivo` | TC-021 |
| RF-03 | RF-03-E03 Clase ninguno | Unitaria | domain: `ReconocerAtractivo` | TC-022 |
| RF-03 | RF-03-E04 Permiso de cámara denegado | Widget | presentation: `ReconocimientoPage` + `ReconocimientoViewModel` | TC-023 |
| RF-03 | RF-03-E05 Permiso denegado permanentemente | Widget | presentation: `ReconocimientoPage` | TC-024 |
| RF-03 | RF-03-E06 Modelo no disponible | Unitaria | data: `ReconocedorTflite` (fallo de carga) + ViewModel | TC-025 |
| RF-03 | RF-03-E07 Reconocimiento sin conexión | Integración | cámara simulada, TFLite, SQLite, cola | TC-026 |
| RF-03 | RF-03-E08 Estabilidad por fotogramas | Unitaria | domain: `ReconocerAtractivo` (ventana de N fotogramas) | TC-027 |
| RF-03 | RF-03-E09 Liberación de la cámara | Widget | presentation: ciclo de vida del adaptador de cámara | TC-028 |
| RF-04 | RF-04-E01 AR disponible | Manual | adaptador AR en dispositivo con ARCore | TC-030 |
| RF-04 | RF-04-E02 Sin soporte ARCore | Widget | presentation: `FichaPage` con `DisponibilidadAr` simulada | TC-031 |
| RF-04 | RF-04-E03 ARCore requiere instalación | Manual | adaptador AR en dispositivo con ARCore desactualizado | TC-032 |
| RF-04 | RF-04-E04 Pérdida de seguimiento | Manual | adaptador AR | TC-033 |
| RF-04 | RF-04-E05 Atractivo sin contenido AR | Widget | presentation: panel AR (organism) | TC-034 |
| RF-04 | RF-04-E06 Liberación de sesión AR | Widget | presentation: ciclo de vida del adaptador AR | TC-035 |
| RF-05 | RF-05-E01 Reproducir narración | Unitaria | presentation: `NarracionViewModel` con `NarradorVoz` simulado | TC-040 |
| RF-05 | RF-05-E02 Pausar y detener | Unitaria | presentation: `NarracionViewModel` | TC-041 |
| RF-05 | RF-05-E03 Voz no disponible | Unitaria | presentation: `NarracionViewModel` + adaptador TTS | TC-042 |
| RF-05 | RF-05-E04 Texto vacío | Widget | presentation: botón Escuchar deshabilitado y `Semantics` | TC-043 |
| RF-05 | RF-05-E05 Detener al salir | Widget | presentation: ciclo de vida | TC-044 |
| RF-05 | RF-05-E06 Narración sin conexión | Manual | adaptador `flutter_tts` en dispositivo sin red | TC-045 |
| RF-06 | RF-06-E01 Mapa con marcadores | Widget | presentation: `MapaPage` + organism de mapa | TC-050 |
| RF-06 | RF-06-E02 Permiso concedido | Unitaria | presentation: `MapaViewModel` con `SensorUbicacion` simulado | TC-051 |
| RF-06 | RF-06-E03 Permiso denegado | Unitaria | presentation: `MapaViewModel` | TC-052 |
| RF-06 | RF-06-E04 GPS desactivado | Unitaria | presentation: `MapaViewModel` | TC-053 |
| RF-06 | RF-06-E05 Cercanos por distancia | Unitaria | domain: `ListarAtractivosCercanos` | TC-054 |
| RF-06 | RF-06-E06 Mapa sin conexión | Manual | caché de teselas en modo avión | TC-055 |
| RF-06 | RF-06-E07 Liberación de sensores | Widget | presentation: cancelación de suscripciones | TC-056 |
| RF-06 | RF-06-E08 Indicador de rumbo | Unitaria | presentation: `MapaViewModel` con `SensorOrientacion` simulado, y widget `indicador_rumbo` | TC-057 |
| RF-07 | RF-07-E01 Ruta calculada | Unitaria | data: `RutaRepositoryImpl` + `OsrmRemoteDataSource` (Dio simulado) | TC-060 |
| RF-07 | RF-07-E02 Ubicación no disponible | Unitaria | domain: `CalcularRutaAAtractivo` | TC-061 |
| RF-07 | RF-07-E03 Sin conexión | Unitaria | data: `RutaRepositoryImpl` (caché `ruta_cache`) | TC-062 |
| RF-07 | RF-07-E04 Timeout o 5xx | Unitaria | data: `OsrmRemoteDataSource` (reintento único) | TC-063 |
| RF-07 | RF-07-E05 Sin ruta | Unitaria | data: `OsrmRemoteDataSource` (`NoRoute`) | TC-064 |
| RF-07 | RF-07-E06 HTTP 429 | Unitaria | data: `OsrmRemoteDataSource` | TC-065 |
| RF-08 | RF-08-E01 Visita con conexión | Unitaria | domain: `RegistrarVisita`; data: `VisitaRepositoryImpl` | TC-070 |
| RF-08 | RF-08-E02 Visita sin conexión | Unitaria | data: `VisitaRepositoryImpl` (transacción SQLite + cola) | TC-071 |
| RF-08 | RF-08-E03 Sincronización al reconectar | Integración | `SincronizarPendientes` + SQLite + Firestore emulador | TC-072 |
| RF-08 | RF-08-E04 Visita duplicada 24 h | Unitaria | domain: `RegistrarVisita` | TC-073 |
| RF-08 | RF-08-E05 Marcar favorito | Unitaria | domain: `AlternarFavorito` | TC-074 |
| RF-08 | RF-08-E06 Quitar favorito | Unitaria | domain: `AlternarFavorito`; data: `FavoritoRepositoryImpl` | TC-075 |
| RF-08 | RF-08-E07 Conflicto de favorito | Unitaria | data: sincronizador (última escritura gana) | TC-076 |
| RF-08 | RF-08-E08 Historial paginado | Unitaria | domain: `ListarVisitas`; data: paginación | TC-077 |
| RF-08 | RF-08-E09 Aislamiento entre usuarios | Integración | reglas de Firestore (emulador) | TC-078 |
| RF-08 | RF-08-E10 Reintentos agotados | Unitaria | data: sincronizador con reloj simulado | TC-079 |
| RF-09 | RF-09-E01 Admin crea atractivo | Integración | reglas + `GuardarAtractivo` (emulador) | TC-080 |
| RF-09 | RF-09-E02 Admin edita atractivo | Integración | reglas (version n+1) y repositorio | TC-081 |
| RF-09 | RF-09-E03 Admin desactiva atractivo | Unitaria | domain: `DesactivarAtractivo` | TC-082 |
| RF-09 | RF-09-E04 Turista intenta editar | Integración | reglas de Firestore (emulador) | TC-083 |
| RF-09 | RF-09-E05 Validación de campos | Unitaria | domain: validadores de `GuardarAtractivo`; reglas | TC-084 |
| RF-09 | RF-09-E06 URL de imagen inválida | Unitaria | domain: validación de `ImagenAtractivo` | TC-085 |
| RF-09 | RF-09-E07 Conflicto de versión | Unitaria | data: `AtractivoRepositoryImpl` (`ConflictoFailure`) | TC-086 |
| RF-09 | RF-09-E08 Administración sin conexión | Unitaria | domain: `GuardarAtractivo` (`SinConexionFailure`) | TC-087 |
| RNF-01 | Latencia de inferencia | Manual | data: `ReconocedorTflite` (benchmark en dispositivo) | TC-101 |
| RNF-02 | Latencia hasta ficha | Manual | flujo reconocimiento a ficha | TC-102 |
| RNF-03 | Fluidez de cámara y UI | Manual | presentation + isolate de inferencia (DevTools) | TC-103 |
| RNF-04 | Memoria y batería | Manual | pantalla de reconocimiento | TC-104 |
| RNF-05 | Tamaño del APK | Manual | build release (`--analyze-size`) | TC-105 |
| RNF-06 | Arranque en frío | Manual | `main.dart` y capa de composición | TC-106 |
| RNF-07 | Catálogo y ficha offline | Integración | SQLite + `AtractivoRepositoryImpl` | TC-107 |
| RNF-08 | Sincronización de pendientes | Unitaria | data: sincronizador y política de backoff | TC-108 |
| RNF-09 | Reglas Firestore | Integración | reglas de seguridad (emulador) | TC-109 |
| RNF-10 | Secretos y transporte | Manual | repositorio, CI y manifiesto Android | TC-110 |
| RNF-11 | Privacidad y logs | Unitaria | `core`: logger y datasources (sin PII) | TC-111 |
| RNF-12 | Accesibilidad | Widget | atoms, molecules y pages del flujo AR | TC-112 |
| RNF-13 | Compatibilidad | Manual | matriz de dispositivos | TC-113 |
| RNF-14 | Degradación controlada | Integración | flujo con fallos simulados | TC-114 |
| RNF-15 | Cobertura de pruebas | Manual | informe lcov de CI | TC-115 |
| RNF-16 | Arquitectura y estilo | Unitaria | prueba de arquitectura de imports y analizador | TC-116 |
| RNF-17 | Precisión del reconocimiento | Manual | modelo TFLite y dataset de validación | TC-117 |
| RNF-18 | Timeouts y latencia de rutas | Unitaria | data: configuración de Dio y `OsrmRemoteDataSource` | TC-118 |
| RNF-19 | Integridad de datos y fechas | Unitaria | data: datasources locales y migraciones (`sqflite_common_ffi`) | TC-119 |
| RNF-20 | Uso responsable de OSM y OSRM | Unitaria | data: interceptor de User-Agent y limitador | TC-120 |
| RNF-21 | Entrega reproducible | Manual | pipeline de build y App Distribution | TC-121 |
| RNF-22 | Fluidez de la vista AR | Manual | adaptador AR en el dispositivo de referencia (DevTools, Perfetto) | TC-122 |

## 8. Inconsistencias detectadas con CLAUDE.md y los ADR

Estado revisado el 2026-11-26.

| ID | Detalle | Estado | Resolución |
|---|---|---|---|
| I-01 | CLAUDE.md sección 11 mencionaba "claves de Google Maps", pero el ADR 0001 descarta Google Maps | Resuelta | Referencia eliminada de CLAUDE.md |
| I-02 | CLAUDE.md sección 2 listaba "reconocimiento" entre las APIs externas con Dio, pero el ADR 0003 lo hace local | Resuelta | CLAUDE.md aclara que el reconocimiento es local y que Dio solo sirve a rutas y a la API turística opcional |
| I-03 | CLAUDE.md sección 11 limitaba el acceso por usuario a `Visita` y `Favorito`; `Reconocimiento` también tiene `usuario` | Resuelta | CLAUDE.md sección 11 incluye `Reconocimiento` (S-04) |
| I-04 | El ADR 0003 nombra "`ReconocimientoRepository` / `ReconocedorImagenes`" de forma ambigua | Resuelta | Se separan: puerto `ReconocedorImagenes` (inferencia) y `ReconocimientoRepository` (persistencia e historial), ver [03, sección 6.2](03-contratos-servicios.md#62-reconocimientorepository-y-puerto-reconocedorimagenes) |
| I-05 | El ADR 0001 exige caché de teselas, pero CLAUDE.md no listaba librería para ello | Resuelta | Decidido en P-03; ver también la enmienda del ADR 0001 (la caché es solo de teselas vistas) |
| I-06 | Cámara, ubicación, sensores, permisos y conectividad no figuraban en CLAUDE.md sección 2 | Resuelta | Aprobadas en P-03 y añadidas a CLAUDE.md |
| I-07 | El enunciado dice "API turística" como servicio externo, pero no estaba definida | Resuelta | Fuera del MVP (P-06); el catálogo vive en Firestore |

## 9. Supuestos y preguntas: decisiones

Estado revisado el 2026-11-26. Las decisiones técnicas siguen las reglas de CLAUDE.md y los ADR 0001 a 0003. P-01 y P-02 fueron confirmadas por el equipo; no quedan preguntas abiertas.

### 9.1 Supuestos

| ID | Supuesto | Estado | Nota |
|---|---|---|---|
| S-01 | `Ruta` no se persiste en Firestore; la última por destino y perfil se guarda en SQLite (`ruta_cache`) | Confirmado | Es un dato derivado y recalculable |
| S-02 | Solo se persisten `Reconocimiento` positivos; las imágenes nunca se guardan | Confirmado | Minimización de datos (P-09) |
| S-03 | `Visita` por acción explícita, sin duplicar dentro de 24 h por atractivo | Confirmado | Ver P-04 |
| S-04 | `Reconocimiento` bajo `usuarios/{uid}/reconocimientos` con regla de propietario | Confirmado | Reflejado en CLAUDE.md sección 11 |
| S-05 | Rol en `usuarios/{uid}.rol`, no modificable por el usuario, leído con `get()` en las reglas | Confirmado | Ver P-08 |
| S-06 | Baja lógica (`activo = false`) y sincronización incremental por `fechaActualizacionUtc` | Confirmado | Evita borrados que el cliente offline no podría detectar |
| S-07 | Leer el catálogo requiere sesión iniciada | Confirmado | Coherente con deny-by-default |
| S-08 | Umbral 0.80, 3 fotogramas consecutivos, margen 0.15 | Confirmado como valor inicial | Se calibran con el dataset de validación (RNF-17); deben ser constantes con nombre |
| S-09 | Entrada del modelo 224x224x3; normalización y tipo por confirmar | Confirmado | Se verifica inspeccionando el modelo exportado |
| S-10 | Ids de `Visita` y `Reconocimiento` generados en el cliente; id de `Favorito` = `atractivoId` | **Modificado** | Se usa el paquete `uuid` (UUID v4) en vez de implementarlo a mano |
| S-11 | Solo español en el MVP | Confirmado | Ver P-12 |
| S-12 | Imágenes del catálogo: assets empaquetados (5 imágenes del MVP) o URL https pública en Firestore; sin Firebase Storage ni descarga con Dio | **Modificado** | Plan Spark (Q-04); sin `path_provider` |
| S-13 | Sincronización solo con la app en primer plano | Confirmado | Evita WorkManager en el MVP |
| S-14 | RF-09 es Posterior; en el MVP el catálogo se siembra por script o consola | Confirmado | Ver P-07 |
| S-15 | SQLite no guarda el correo | Confirmado | Minimización de datos |
| S-16 | minSdk 24 | Confirmado | ARCore exige Android 7.0 (API 24) o superior |
| S-17 | Políticas de OSM y OSRM no verificadas | **Verificado en parte** | Ver abajo |

**Verificación de S-17 (2026-11-26):**
- Teselas de OSM ([política oficial](https://operations.osmfoundation.org/policies/tiles/)): la descarga masiva o precarga para uso offline está prohibida en el servidor público. Se exige un `User-Agent` que identifique la app, respetar la caché HTTP (mínimo 7 días) y un máximo de 2 conexiones de descarga. Consecuencia: la caché offline del mapa solo puede contener teselas que el usuario ya vio (ver enmienda del ADR 0001).
- OSRM demo ([política de uso](https://github.com/Project-OSRM/osrm-backend/wiki/API%20Usage%20Policy)): lo opera FOSSGIS, sin garantías y con acceso revocable en cualquier momento; el uso intensivo está prohibido. No se encontró un límite oficial de 1 petición por segundo: el límite de RNF-20 (≤ 1 petición/s) es un tope autoimpuesto conservador, no una cifra de la política.
- Sin verificar: qué perfiles ofrece hoy cada servidor público. Antes de implementar RF-07 hay que hacer una llamada de prueba con el perfil a pie y confirmar la URL base.

### 9.2 Preguntas

| ID | Decisión | Estado |
|---|---|---|
| P-01 | Ciudad Quito (Pichincha, Ecuador) y 5 atractivos con coordenadas: Basílica del Voto Nacional, Iglesia de la Compañía de Jesús, Monumento a la Independencia (Plaza Grande), Virgen del Panecillo y Monumento a la Mitad del Mundo. Detalle y notas de dataset en la sección 1.3; etiquetas en [03, sección 5.3](03-contratos-servicios.md#53-modelo-tensorflow-lite) | Resuelta |
| P-02 | Dispositivo de referencia: Xiaomi Redmi K50 Gaming (Snapdragon 8 Gen 1, soporte de ARCore). Fija los umbrales de los RNF: latencia de inferencia TFLite < 300 ms (RNF-01) y vista AR ≥ 30 fps (RNF-22). Ver sección 6 | Resuelta |
| P-03 | Se aprueban `camera`, `geolocator`, `sensors_plus`, `permission_handler`, `connectivity_plus` y `uuid`: cada una cubre una necesidad del enunciado y se aísla en `data` o en adaptadores de `presentation`. **Caché de teselas:** una librería para teselas vistas, sin precarga masiva; candidatas `flutter_map_tile_caching` o `flutter_map_cache`, a elegir al implementar. **Paquete AR:** se decide tras un spike técnico y se registra en un ADR 0004. Candidatas vigentes: `arcore_flutter_plus` y `ar_flutter_plugin_2`. Descartadas: `arcore_flutter_plugin` (inactivo) y `ar_flutter_plugin_flutterflow` (discontinuado) | Resuelta, salvo elección final de caché y AR |
| P-04 | `Visita` por acción explícita ("Marcar como visitado"): reconocer un atractivo no prueba que se esté en el lugar (puede ser una foto). Se permiten varias visitas al mismo atractivo en días distintos; dentro de 24 h no se duplica | Resuelta |
| P-05 | Al cerrar sesión con operaciones pendientes: si hay conexión, se sincroniza antes de salir; si no la hay, se advierte con la cantidad de operaciones pendientes y el usuario elige entre cancelar o cerrar sesión descartándolas. Nunca se descartan sin aviso | Resuelta |
| P-06 | Sin API turística externa en el MVP: el catálogo vive en Firestore. El contrato opcional de [03, sección 5.5](03-contratos-servicios.md#55-api-turística-externa-opcional-por-definir) queda como extensión futura. Los servicios externos del MVP son OSRM, teselas OSM y Firebase | Resuelta |
| P-07 | RF-09 sin interfaz de administración en el MVP (siembra por script). Como el enunciado lista la administración como funcionalidad, se planifica como primera iteración posterior al MVP: CRUD mínimo de `AtractivoTuristico` para el rol administrador | Resuelta |
| P-08 | Rol por documento con reglas (S-05): las custom claims exigirían Admin SDK o Cloud Functions, innecesarias en el MVP. Condiciones: las reglas impiden que el usuario escriba su propio `rol` y se prueban con Firebase Emulator (TC-078, TC-083, TC-109) | Resuelta |
| P-09 | No se registran los intentos no reconocidos en el MVP (privacidad y minimización de datos). Las métricas del modelo se obtienen con el dataset de validación, no con datos de usuarios | Resuelta |
| P-10 | Panel 2D anclado en la escena AR en el MVP; los modelos 3D son posteriores (sin Storage en el plan Spark). Como `camera` y ARCore no pueden usar la cámara a la vez, el flujo es: reconocer con `camera`, liberar el controlador, abrir la sesión AR y reabrir `camera` al volver | Resuelta |
| P-11 | El demo público de OSRM se usa solo en desarrollo y en la demostración académica, con `User-Agent` identificable, tope de peticiones y caché de la última ruta. Perfil principal a pie (`PerfilRuta.aPie`); en coche es opcional. Sin origen manual en el MVP: si no hay ubicación se muestra un mensaje claro. Para uso real, instancia propia. Verificar el perfil a pie con una llamada de prueba (ver S-17) | Resuelta |
| P-12 | Solo español en el MVP. El idioma de `flutter_tts` se recibe como parámetro, para añadir idiomas sin cambiar el dominio | Resuelta |
