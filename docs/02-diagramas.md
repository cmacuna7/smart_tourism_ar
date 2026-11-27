# Smart Tourism AR - Diagramas

Documentos relacionados: [Requisitos](01-requisitos.md) | [Contratos de servicios](03-contratos-servicios.md) | [Reglas del proyecto](../CLAUDE.md) | ADR: [0001](adr/0001-mapas-openstreetmap-flutter-map.md), [0002](adr/0002-persistencia-local-sqflite.md), [0003](adr/0003-reconocimiento-tflite-local.md).

Todos los diagramas están en Mermaid. Los nombres de entidades y campos coinciden con [03](03-contratos-servicios.md). Los supuestos (S-nn) y preguntas (P-nn) se definen en [01, sección 9](01-requisitos.md#9-supuestos-y-preguntas-abiertas).

## 1. Modelo de datos en Cloud Firestore

Firestore es la fuente remota. Cada documento de usuario cuelga de `usuarios/{uid}`, de modo que las reglas de seguridad aíslan los datos por propietario.

```mermaid
erDiagram
    Usuario ||--o{ Visita : registra
    Usuario ||--o{ Favorito : marca
    Usuario ||--o{ Reconocimiento : realiza
    Usuario ||--o{ Ruta : solicita
    AtractivoTuristico ||--o{ Visita : "es visitado en"
    AtractivoTuristico ||--o{ Favorito : "es marcado en"
    AtractivoTuristico ||--o{ Reconocimiento : "es detectado en"
    AtractivoTuristico ||--o{ Ruta : "es destino de"
    Reconocimiento |o--o| Visita : origina

    Usuario {
        string id PK "usuarios/uid - uid de Firebase Auth"
        string nombre
        string correo
        string rol "turista o administrador"
        timestamp fechaCreacionUtc
    }

    AtractivoTuristico {
        string id PK "atractivos/id - slug estable"
        string nombre
        string descripcionHistorica
        string descripcionCultural
        string categoria
        number latitud
        number longitud
        string direccion "opcional"
        array imagenes "orden, rutaAsset, url"
        map contenidoAr "titulo, datosClave, modelo3dUrl"
        string textoNarracion
        string etiquetaModelo "etiqueta TFLite, opcional"
        string idioma
        boolean activo "baja logica"
        number version "control optimista"
        timestamp fechaActualizacionUtc
        string actualizadoPor FK
    }

    Reconocimiento {
        string id PK "usuarios/uid/reconocimientos/id"
        string usuarioId FK
        string atractivoId FK
        string etiqueta
        number confianza "0 a 1"
        number umbralAplicado
        string versionModelo
        timestamp fechaUtc
    }

    Ruta {
        string id PK "usuarios/uid/rutas/id - opcional, no se persiste en el MVP"
        string usuarioId FK
        string atractivoDestinoId FK
        number origenLatitud
        number origenLongitud
        number destinoLatitud
        number destinoLongitud
        number distanciaMetros
        number duracionSegundos
        string perfil
        timestamp fechaCalculoUtc
    }

    Visita {
        string id PK "usuarios/uid/visitas/id - UUID del cliente"
        string usuarioId FK
        string atractivoId FK
        timestamp fechaUtc
        string origen "reconocimiento, manual o geolocalizacion"
        string reconocimientoId FK "opcional"
    }

    Favorito {
        string id PK "usuarios/uid/favoritos/atractivoId"
        string usuarioId FK
        string atractivoId FK
        timestamp fechaUtc
    }
```

**Explicación.** `Usuario`, `AtractivoTuristico` y las subcolecciones de usuario (`visitas`, `favoritos`, `reconocimientos`) son las colecciones reales del MVP. `Ruta` se calcula bajo demanda y no se persiste en Firestore en el MVP (supuesto S-01); aparece como colección opcional por completitud del enunciado. El id de `Favorito` es el `atractivoId`, lo que hace imposible duplicarlo y vuelve idempotente la escritura. `Visita` y `Reconocimiento` usan un UUID generado en el cliente (S-10) para que el reintento de una operación no cree duplicados. El catálogo usa baja lógica (`activo`) y `version` para el control optimista; las reglas validan ambos ([03, sección 3.3](03-contratos-servicios.md#33-reglas-de-seguridad-propuestas)).

## 2. Modelo de datos en SQLite (sqflite)

SQLite es la fuente local y soporta el modo offline (ADR 0002). Además de la caché del catálogo, guarda los datos del usuario y una cola de sincronización.

```mermaid
erDiagram
    usuario ||--o{ favorito : tiene
    usuario ||--o{ visita : registra
    usuario ||--o{ reconocimiento : realiza
    usuario ||--o{ ruta_cache : calcula
    usuario ||--o{ cola_sincronizacion : "encola operaciones"
    atractivo ||--o{ atractivo_imagen : "tiene imagenes"
    atractivo ||--o{ favorito : "es favorito en"
    atractivo ||--o{ visita : "es visitado en"
    atractivo ||--o{ reconocimiento : "es detectado en"
    atractivo ||--o{ ruta_cache : "es destino de"
    reconocimiento |o--o| visita : origina

    usuario {
        TEXT id PK "uid de Firebase Auth"
        TEXT nombre
        TEXT rol "CHECK turista o administrador"
        TEXT fecha_creacion_utc
    }

    atractivo {
        TEXT id PK
        TEXT nombre
        TEXT descripcion_historica
        TEXT descripcion_cultural
        TEXT categoria
        REAL latitud "CHECK -90 a 90"
        REAL longitud "CHECK -180 a 180"
        TEXT direccion
        TEXT contenido_ar "JSON serializado"
        TEXT texto_narracion
        TEXT etiqueta_modelo UK
        TEXT idioma
        INTEGER activo "CHECK 0 o 1"
        INTEGER version
        TEXT fecha_actualizacion_utc
        TEXT fecha_sincronizacion_utc
    }

    atractivo_imagen {
        INTEGER id PK
        TEXT atractivo_id FK
        INTEGER orden "UNIQUE con atractivo_id"
        TEXT url
        TEXT ruta_local "archivo descargado"
    }

    favorito {
        TEXT usuario_id PK, FK
        TEXT atractivo_id PK, FK
        TEXT fecha_utc
    }

    visita {
        TEXT id PK
        TEXT usuario_id FK
        TEXT atractivo_id FK
        TEXT fecha_utc
        TEXT origen "CHECK"
        TEXT reconocimiento_id FK "opcional"
    }

    reconocimiento {
        TEXT id PK
        TEXT usuario_id FK
        TEXT atractivo_id FK
        TEXT etiqueta
        REAL confianza "CHECK 0 a 1"
        REAL umbral_aplicado
        TEXT version_modelo
        TEXT fecha_utc
    }

    ruta_cache {
        TEXT id PK
        TEXT usuario_id FK
        TEXT atractivo_destino_id FK
        REAL origen_latitud
        REAL origen_longitud
        INTEGER distancia_metros "CHECK mayor o igual a 0"
        INTEGER duracion_segundos "CHECK mayor o igual a 0"
        TEXT perfil "UNIQUE con usuario y destino"
        TEXT geometria "JSON de coordenadas"
        TEXT fecha_calculo_utc
    }

    cola_sincronizacion {
        INTEGER id PK
        TEXT usuario_id FK
        TEXT entidad "visita, favorito o reconocimiento"
        TEXT entidad_id "UNIQUE con usuario y entidad"
        TEXT operacion "crear o eliminar"
        TEXT payload "JSON"
        INTEGER intentos
        TEXT proximo_intento_utc
        TEXT estado "pendiente, en_proceso o fallida"
        TEXT ultimo_error
        TEXT fecha_creacion_utc
    }

    metadatos_sync {
        TEXT clave PK
        TEXT valor "ultima_sync_catalogo_utc"
    }
```

**Explicación.** El DDL completo está en [03, sección 4](03-contratos-servicios.md#4-esquema-sqlite-sqflite). `metadatos_sync` no tiene relaciones: guarda el cursor de sincronización incremental del catálogo. `cola_sincronizacion` impide encolar dos operaciones para la misma entidad mediante `UNIQUE (usuario_id, entidad, entidad_id)`; una nueva operación sobre la misma entidad sustituye a la anterior (por ejemplo, marcar y luego desmarcar un favorito sin conexión deja solo la operación `eliminar`, que es inocua si el documento remoto no existe).

### 2.1 Diferencias entre el modelo Firestore y el modelo SQLite

| Aspecto | Firestore | SQLite |
|---|---|---|
| Papel | Fuente remota de verdad compartida | Caché y modo offline, y buffer de escrituras |
| Estructura | Colecciones y subcolecciones por usuario; documentos con mapas y arreglos | Tablas relacionales normalizadas (`atractivo_imagen` separada) |
| Integridad | Reglas de seguridad (validación de campos, propietario, rol) | `PRIMARY KEY`, `UNIQUE`, `FOREIGN KEY`, `CHECK` |
| Identidad del usuario | Implícita en la ruta `usuarios/{uid}/...`; `usuarioId` se duplica para validar en reglas | Columna `usuario_id` explícita (la base puede cambiar de usuario) |
| Fechas | `timestamp` (UTC) | `TEXT` ISO-8601 con sufijo `Z` (UTC) |
| Coordenadas | `latitud` y `longitud` numéricos | `REAL` con `CHECK` de rango |
| Contenido AR | `map` | `TEXT` con JSON serializado |
| `Ruta` | Opcional, no persistida en el MVP | `ruta_cache`: última ruta por usuario, destino y perfil |
| Datos exclusivos | - | `cola_sincronizacion`, `metadatos_sync`, `ruta_local` de imágenes, `fecha_sincronizacion_utc` |
| Correo del usuario | Se guarda en `usuarios/{uid}` | No se guarda (minimización, S-15) |
| Borrado | Catálogo: baja lógica; datos de usuario: borrado permitido al propietario | Catálogo: baja lógica; al cerrar sesión se borran los datos del usuario |

## 3. Flujo Cámara a TFLite a AR a TTS

```mermaid
sequenceDiagram
    autonumber
    actor U as Turista
    participant P as ReconocimientoPage
    participant VM as ReconocimientoViewModel
    participant CAM as AdaptadorCamara
    participant UC as ReconocerAtractivo
    participant REC as ReconocedorImagenes TFLite
    participant ATR as AtractivoRepository
    participant RR as ReconocimientoRepository
    participant AR as AdaptadorAR
    participant TTS as NarradorVoz
    participant UV as RegistrarVisita

    U->>P: abre la pantalla de reconocimiento
    P->>VM: iniciar
    VM->>CAM: solicitar permiso de camara con explicacion previa
    alt permiso denegado
        CAM-->>VM: PermisoDenegado o DenegadoPermanente
        VM-->>P: estado permisoDenegado con opciones reintentar, ajustes o catalogo
    else permiso concedido
        CAM-->>VM: flujo de fotogramas
        loop un fotograma cada 200 a 500 ms hasta reconocer
            VM->>UC: call con el fotograma
            UC->>REC: clasificar en isolate aparte del hilo de UI
            REC-->>UC: etiqueta y confianza
            alt etiqueta ninguno o confianza menor al umbral
                UC-->>VM: NoReconocido
                VM-->>P: estado buscando o noReconocido tras 10 s
            else confianza mayor o igual al umbral
                UC->>UC: acumula la ventana de N fotogramas
                alt ventana aun inestable
                    UC-->>VM: CandidatoEnCurso
                else N fotogramas consecutivos con la misma etiqueta
                    UC->>ATR: obtenerPorEtiqueta
                    ATR-->>UC: AtractivoTuristico desde SQLite
                    UC->>RR: registrar Reconocimiento con versionModelo y fechaUtc
                    RR-->>UC: Exito guardado en SQLite y cola
                    UC-->>VM: Reconocido con el atractivo
                end
            end
        end
        VM->>CAM: detener y liberar la camara
        VM-->>P: navega a la ficha del atractivo
        P->>AR: verificar disponibilidad de ARCore
        alt ARCore disponible
            AR-->>P: disponible
            P->>AR: mostrar panel contextual con contenidoAr
        else sin soporte o instalacion rechazada
            AR-->>P: no disponible
            P-->>U: ficha sin AR con mensaje claro
        end
        opt el usuario pulsa Escuchar
            U->>P: Escuchar
            P->>TTS: hablar textoNarracion en espanol
            alt voz disponible
                TTS-->>P: narrando
                TTS-->>P: narracion completada
            else voz no disponible o error del motor
                TTS-->>P: error
                P-->>U: mensaje y el texto sigue visible
            end
        end
        opt el usuario pulsa Marcar como visitado
            U->>P: Marcar como visitado
            P->>UV: call con atractivoId y reconocimientoId
            UV-->>P: Exito o ya registrada hoy
        end
    end
    U->>P: sale de la pantalla
    P->>AR: liberar sesion AR
    P->>TTS: detener
```

**Explicación.** La inferencia corre fuera del hilo de UI (ADR 0003). El caso de uso `ReconocerAtractivo` concentra las reglas de negocio: descarta la clase "ninguno", aplica el umbral de confianza y exige N fotogramas consecutivos estables (propuestas S-08). Solo un reconocimiento positivo y estable se persiste como `Reconocimiento`, con la versión del modelo; los intentos no reconocidos no se guardan (S-02). La `Visita` es una acción explícita del usuario, no automática (S-03, pregunta P-04). El AR y la voz son adaptadores de `presentation`; la ausencia de ARCore o de voz degrada a la ficha con texto sin interrumpir el flujo (RF-04, RF-05). Al salir se liberan cámara, sesión AR y TTS (CLAUDE.md sección 10).

## 4. Flujo de sincronización offline

```mermaid
sequenceDiagram
    autonumber
    participant VM as ViewModel
    participant UC as UseCases
    participant AR as AtractivoRepositoryImpl
    participant VR as VisitaRepositoryImpl
    participant LOC as DataSource local SQLite
    participant COLA as cola_sincronizacion
    participant SYNC as SincronizadorPendientes
    participant NET as MonitorConectividad
    participant REM as DataSource remoto Firestore

    Note over VM,REM: A. Lectura offline-first del catalogo
    VM->>UC: ObtenerCatalogo
    UC->>AR: obtenerCatalogo
    AR->>LOC: leer atractivos activos
    LOC-->>AR: lista local
    AR-->>VM: lista inmediata desde SQLite
    alt hay conexion
        VM->>UC: RefrescarCatalogo
        UC->>AR: refrescarCatalogo
        AR->>LOC: leer ultima_sync_catalogo_utc
        AR->>REM: atractivos con fechaActualizacionUtc posterior al cursor
        alt respuesta correcta
            REM-->>AR: documentos nuevos o modificados incluidos los inactivos
            AR->>LOC: upsert en una transaccion y avanzar el cursor
            AR-->>VM: lista actualizada
        else timeout o error del servidor
            REM-->>AR: error
            AR-->>VM: Fallo recuperable y se conserva la cache
        end
    else sin conexion
        AR-->>VM: Fallo SinConexion con la lista local ya mostrada
    end

    Note over VM,REM: B. Escritura local primero de Visita o Favorito
    VM->>UC: RegistrarVisita o AlternarFavorito
    UC->>VR: registrar
    VR->>LOC: transaccion corta
    LOC->>LOC: insertar o eliminar en la tabla de la entidad
    LOC->>COLA: upsert de la operacion pendiente
    LOC-->>VR: confirmado
    VR-->>VM: Exito y la UI muestra Pendiente de sincronizar
    VR->>SYNC: solicitar sincronizacion si hay conexion

    Note over VM,REM: C. Sincronizacion con reintentos y conflictos
    NET-->>SYNC: conexion recuperada o app en primer plano
    SYNC->>COLA: tomar operaciones pendientes con proximo_intento vencido
    loop cada operacion en orden de creacion
        SYNC->>COLA: marcar en_proceso
        SYNC->>REM: crear o eliminar documento con id idempotente
        alt exito
            REM-->>SYNC: confirmado
            SYNC->>COLA: eliminar la entrada
        else el documento ya existe con los mismos datos
            REM-->>SYNC: sin cambios
            SYNC->>COLA: eliminar la entrada
        else conflicto de favorito con fechaUtc remota posterior
            REM-->>SYNC: estado remoto mas reciente
            SYNC->>LOC: alinear el estado local al remoto
            SYNC->>COLA: eliminar la entrada
        else error recuperable timeout 5xx o sin red
            REM-->>SYNC: error
            SYNC->>COLA: intentos mas uno y proximo_intento con backoff exponencial y jitter
        else error no recuperable permission-denied o datos invalidos
            REM-->>SYNC: error definitivo
            SYNC->>COLA: estado fallida con ultimo_error
        end
        opt intentos igual a 8
            SYNC->>COLA: estado fallida y avisar a la UI
        end
    end
    SYNC-->>VM: ResumenSincronizacion con pendientes y fallidas
```

**Explicación.** Parte A: la UI siempre pinta primero lo de SQLite y refresca de forma incremental con el cursor `ultima_sync_catalogo_utc`; en caso de error o falta de red se conserva la caché (RF-02, RNF-07). Para el catálogo el servidor siempre gana, porque los clientes no lo escriben. Parte B: la escritura local y el encolado ocurren en una única transacción SQLite corta, sin llamadas de red dentro, de modo que no puede haber cambios sin cola ni cola sin cambios. Parte C: el sincronizador procesa en orden, con reintentos acotados. Espera propuesta: `min(2 s x 2^intentos, 300 s)` más jitter de hasta 20 %, máximo 8 intentos (RNF-08). Resolución de conflictos: `Visita` es solo de inserción con id idempotente, por lo que no hay conflicto real; `Favorito` usa la regla de la última escritura según `fechaUtc` (limitación: depende del reloj del dispositivo, y un borrado remoto no deja marca de borrado); el catálogo lo gobierna el servidor. Una entrada fallida no se pierde y puede reintentarse manualmente (RF-08-E10).

## 5. Diagrama de componentes

### 5.1 Regla de dependencias

```mermaid
flowchart LR
    PRES["presentation"] --> DOM["domain - Dart puro"]
    DATA["data"] --> DOM
    APP["app y core - composicion"] --> PRES
    APP --> DATA
    APP --> DOM
```

`domain` no depende de nada. `presentation` y `data` dependen de `domain` y nunca entre sí. Solo la capa de composición (`app/`) conoce a ambas para inyectar las implementaciones con Riverpod.

### 5.2 Componentes de Clean Architecture, MVVM y Atomic Design

```mermaid
flowchart TB
    subgraph APPL["app y core - composicion"]
        ROUTER["GoRouter con redirect por sesion"]
        DI["Providers de inyeccion Riverpod"]
        TEMA["Tema Material 3"]
        FAIL["core - Failure, Resultado, logger"]
    end

    subgraph PRES["presentation - MVVM y Atomic Design"]
        PAGES["Pages - unicas conectadas al ViewModel"]
        TPL["Templates"]
        ORG["Organisms"]
        MOL["Molecules"]
        ATO["Atoms"]
        VM["ViewModels - Notifier y AsyncNotifier con estado inmutable"]
        ADP["Adaptadores - Camara, AR ARCore, TTS flutter_tts"]
    end

    subgraph DOM["domain - Dart puro"]
        UCS["UseCases - una accion de negocio con call"]
        ENT["Entities - Usuario, AtractivoTuristico, Reconocimiento, Ruta, Visita, Favorito"]
        CON["Contratos - AuthRepository, AtractivoRepository, ReconocimientoRepository, RutaRepository, VisitaRepository, FavoritoRepository, SincronizacionRepository"]
        PUE["Puertos - ReconocedorImagenes, SensorUbicacion, SensorOrientacion, MonitorConectividad"]
    end

    subgraph DATA["data"]
        IMP["Repository Implementations - deciden remoto o local y sincronizan la cache"]
        MOD["Models - DTO fromFirestore, fromJson, toMap"]
        subgraph DSR["DataSources remote"]
            RAUTH["AuthRemoteDataSource"]
            RFS["Firestore DataSources"]
            ROSRM["OsrmRemoteDataSource - Dio"]
        end
        subgraph DSL["DataSources local"]
            LSQL["SQLite DataSources - sqflite"]
            LPREF["PreferenciasLocalDataSource - SharedPreferences"]
            LTFL["ReconocedorTflite - tflite_flutter"]
            LSEN["Sensores y conectividad"]
        end
    end

    subgraph EXT["Integraciones externas"]
        FAUTH["Firebase Auth"]
        FSTORE["Cloud Firestore"]
        OSRM["OSRM"]
        OSM["Teselas OpenStreetMap"]
        MODELO["Asset modelo TFLite"]
        HW["Camara, GPS, giroscopio, magnetometro"]
        ARC["ARCore"]
        TTSM["Motor TTS del dispositivo"]
        TUR["API turistica opcional"]
    end

    PAGES --> TPL --> ORG --> MOL --> ATO
    PAGES -->|"observa estado y envia eventos"| VM
    VM -->|"invoca"| UCS
    UCS --> CON
    UCS --> PUE
    UCS --> ENT
    CON --> ENT
    PUE --> ENT

    IMP -.->|"implementa"| CON
    IMP -.->|"implementa"| PUE
    IMP --> MOD
    IMP --> DSR
    IMP --> DSL
    MOD --> ENT

    RAUTH --> FAUTH
    RFS --> FSTORE
    ROSRM --> OSRM
    ROSRM -.-> TUR
    LTFL --> MODELO
    LSEN --> HW

    ADP --> HW
    ADP --> ARC
    ADP --> TTSM
    PAGES --> ADP
    PAGES -->|"mapa flutter_map"| OSM

    DI -.->|"inyecta"| VM
    DI -.->|"inyecta"| IMP
    ROUTER --> PAGES
    TEMA --> PAGES
    UCS --> FAIL
```

**Explicación.** Las flechas continuas son dependencias de código; las punteadas con "implementa" indican que `data` implementa contratos de `domain` (inversión de dependencias). `presentation` solo habla con `domain` a través de ViewModels y UseCases; nunca ve `Models` ni DataSources. Los adaptadores de cámara, AR y TTS son la excepción permitida por CLAUDE.md sección 3 y viven en `presentation`; el mapa de `flutter_map` también (ADR 0001). La inferencia TFLite y los sensores se exponen a `domain` como puertos y se implementan en `data`, por lo que las pruebas de dominio usan un reconocedor simulado (ADR 0003). Atomic Design: solo las `Pages` se conectan al ViewModel; atoms, molecules, organisms y templates reciben datos y callbacks por parámetros. La API turística externa es opcional y está por definir (P-06).

## 6. Estados del reconocimiento y la AR

```mermaid
stateDiagram-v2
    [*] --> VerificandoPermiso
    VerificandoPermiso --> Inicializando: permiso de camara concedido
    VerificandoPermiso --> SolicitandoPermiso: permiso no concedido

    SolicitandoPermiso --> Inicializando: concedido
    SolicitandoPermiso --> PermisoDenegado: denegado
    SolicitandoPermiso --> PermisoDenegadoPermanente: no volver a preguntar
    PermisoDenegado --> SolicitandoPermiso: reintentar
    PermisoDenegado --> ElegirDelCatalogo: elegir del catalogo
    PermisoDenegadoPermanente --> VerificandoPermiso: regresa de los ajustes
    PermisoDenegadoPermanente --> ElegirDelCatalogo: elegir del catalogo

    Inicializando --> Buscando: camara y modelo listos
    Inicializando --> Error: fallo de camara o del modelo

    Buscando --> Reconociendo: confianza mayor o igual al umbral
    Reconociendo --> Buscando: ventana inestable o clase ninguno
    Reconociendo --> Reconocido: N fotogramas estables
    Buscando --> NoReconocido: 10 s sin candidato
    NoReconocido --> Buscando: reintentar

    Reconocido --> Ficha: registrar Reconocimiento y abrir ficha
    ElegirDelCatalogo --> Ficha: atractivo elegido

    state Ficha {
        [*] --> VerificandoArcore
        VerificandoArcore --> MostrandoAR: ARCore disponible
        VerificandoArcore --> InstalandoArcore: requiere instalar o actualizar
        VerificandoArcore --> SinSoporteArcore: dispositivo no compatible
        InstalandoArcore --> MostrandoAR: instalado
        InstalandoArcore --> SinSoporteArcore: rechazado o fallido
        MostrandoAR --> SeguimientoPerdido: ARCore pierde el seguimiento
        SeguimientoPerdido --> MostrandoAR: seguimiento recuperado
        SinSoporteArcore --> FichaSinAR: mostrar ficha sin AR
        --
        [*] --> NarracionInactiva
        NarracionInactiva --> Narrando: escuchar
        Narrando --> NarracionPausada: pausar
        NarracionPausada --> Narrando: reanudar
        Narrando --> NarracionInactiva: termina o detener
        NarracionPausada --> NarracionInactiva: detener
        Narrando --> NarracionNoDisponible: voz no disponible
    }

    Ficha --> Buscando: escanear otro atractivo
    Ficha --> Liberando: salir
    Buscando --> Liberando: salir o segundo plano
    NoReconocido --> Liberando: salir
    Error --> Liberando: salir
    Error --> ElegirDelCatalogo: elegir del catalogo
    Liberando --> [*]
```

**Explicación.** El diagrama cubre el ciclo completo de RF-03, RF-04 y RF-05. Los estados de permiso (`SolicitandoPermiso`, `PermisoDenegado`, `PermisoDenegadoPermanente`) siempre ofrecen una salida útil: reintentar, abrir ajustes o elegir un atractivo del catálogo. `Buscando`, `Reconociendo` y `NoReconocido` modelan el umbral de confianza, la estabilidad por fotogramas y el tiempo de espera de 10 s (propuestas S-08). Dentro de `Ficha` hay dos regiones paralelas: la visualización (AR o ficha sin AR, con `SinSoporteArcore` e `InstalandoArcore`) y la narración, independientes entre sí. `Liberando` representa la liberación de cámara, sesión AR, TTS y suscripciones a sensores, que debe ocurrir al salir desde cualquier estado (por brevedad solo se dibujan las flechas desde los estados principales).
