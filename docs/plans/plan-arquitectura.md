# Plan de arquitectura: Smart Tourism AR

- **Estado:** Propuesta. Riesgo **ALTO**: el paquete AR no se pudo verificar, hay dependencia de hardware y la caché se aparta de CLAUDE.md. Necesita la aprobación del usuario antes de crear código. **Aprobado por el usuario** (plano completo, 11 puntos, y Q-01 a Q-07; ver sección 11.2). Fase 0 autorizada.
- **Fecha:** 2026-11-26
- **Autor:** system-architect (solo lectura)
- **Fuentes:** `CLAUDE.md`, ADR 0001 (con enmienda), 0002 y 0003, `docs/01-requisitos.md`, `docs/02-diagramas.md`, `docs/03-contratos-servicios.md`.

Leyenda de evidencia, usada en todo el documento:
- **[C7]**: verificado con context7 en esta sesión.
- **[Doc]**: tomado de los documentos del proyecto.
- **[NV]**: no verificado; sale de conocimiento previo y hay que confirmarlo.
- **[Rec]**: recomendación del arquitecto.

---

## 1. Resumen ejecutivo y restricciones

Este plano define cómo construir la app Android Smart Tourism AR. El flujo del MVP es: login, catálogo offline-first, reconocimiento TFLite local, ficha con AR y voz, ruta OSRM y visita/favorito con sincronización. La base es Flutter con Clean Architecture en 3 capas estrictas, MVVM con Riverpod, Atomic Design y Material 3 (CLAUDE.md, secciones 1 a 5).

Restricciones que no se reabren [Doc]:
- **Stack fijo:** GoRouter, Riverpod, Firebase (Auth y Firestore; sin Storage, plan Spark), `sqflite` (ADR 0002), Dio con timeouts, `flutter_tts`, `flutter_map` + OSRM (ADR 0001), TFLite local con 5 atractivos de Quito más la clase `ninguno` (ADR 0003) y ARCore.
- **Dominio en Dart puro.** Las librerías de integración solo se usan en `data`, o en adaptadores de `presentation` para cámara, AR y TTS (CLAUDE.md, sección 2).
- **Dispositivo de referencia:** Xiaomi Redmi K50 Gaming.
  - RNF-01: inferencia con p95 < 300 ms.
  - RNF-03: preview a 30 fps o más, sin bloqueos de UI de más de 100 ms, análisis a 2-5 fps.
  - RNF-22: vista AR a 30 fps o más.
- **Offline del MVP:** catálogo y ficha desde SQLite (RNF-07). El mapa offline es de mejor esfuerzo, solo con teselas ya vistas (enmienda del ADR 0001).
- **minSdk 24** (ARCore, S-16). La app es "AR Optional" y debe instalarse también en dispositivos sin ARCore (RNF-13).

Decisiones principales de este plano [Rec]:

| # | Decisión | Sección |
|---|---|---|
| D-01 | Paquete AR: spike comparativo con preferencia provisional por `arcore_flutter_plus`. La decisión final queda en el ADR 0004 | 2.2 |
| D-02 | Caché de teselas: usar la **caché integrada de `flutter_map` (desde la v8.2)**, sin librería adicional. Se aparta del texto de CLAUDE.md, por eso hay que aprobarla | 2.3 |
| D-03 | Riverpod 3 **sin** `riverpod_generator` ni `build_runner`. Mocks con `mocktail` (sin generación de código) | 2.1, 6 |
| D-04 | Composición de dependencias: cada feature declara sus providers de contratos (sin implementación) y `app/di` los sobrescribe con las implementaciones de `data` | 6.1 |
| D-05 | Persistencia de Firestore **desactivada**. SQLite y su cola son la única fuente offline | 5.2 |
| D-06 | Inferencia en un **isolate de trabajo de larga vida** que hace preprocesado e inferencia. La cámara entrega fotogramas por demanda (modelo *pull*), no un stream continuo | 4.3 |
| D-07 | La AR es una ruta propia (`/atractivos/:id/ar`) que se abre desde la ficha. El ciclo de vida de la ruta gobierna la sesión AR | 4.4 |
| D-08 | Shell de navegación con `ShellRoute` sin estado, para que las páginas ocultas liberen sensores (RF-06-E07) | 6.3 |

---

## 2. Paquetes vigentes

### 2.1 Tabla de paquetes

"Versión verificada" solo recoge lo que context7 devolvió explícitamente. Donde no hubo versión, se fija con `flutter pub add` en la Fase 0 y queda en `pubspec.lock` versionado (RNF-21). **No se inventan versiones.**

| Paquete | Versión verificada | Para qué | Capa permitida | Verificación | Riesgo |
|---|---|---|---|---|---|
| Flutter SDK / Dart | Flutter **3.44** con Dart **3.12** como base (existe: la doc de Flutter exige KGP 2.0.0 o superior desde 3.44 y `go_router` 18.0.0 pide Flutter 3.44/Dart 3.12) | Framework | - | [C7] parcial. La versión estable exacta a nov. 2026 está [NV]. Se fija en la Fase 0 | Medio (cambios de Gradle y Kotlin) |
| `flutter_riverpod` | **3.4.2** (la doc de context7 apunta a 3.4.2) | Estado, ViewModels y DI | `presentation`, `app` | [C7]: `ProviderScope(overrides:)`, `ProviderContainer.test`, `AsyncNotifierProvider`, `.autoDispose`, `ref.onDispose`, parámetro `retry` | Bajo |
| `riverpod_generator` | No se usa | - | - | Decisión: evita `build_runner`, igual que el espíritu del ADR 0002 | - |
| `go_router` | **18.1.1** (changelog). La 18.0.0 exige Flutter 3.44/Dart 3.12 | Navegación, `redirect`, `ShellRoute` | `app/router`; en las pages solo `context.go*` | [C7]. Impacto de "migrates to material_ui" en los imports del proyecto: [NV] | Bajo-medio |
| `firebase_core` | No obtenida. BoM Android de la rama main de FlutterFire: 35.1.0 | Inicialización | `data`, `app` (arranque) | [C7] parcial (BoM). Versión del paquete: [NV] | Medio (AGP/compileSdk) |
| `firebase_auth` | No obtenida | Registro, login, sesión | `data` | [C7]: códigos `invalid-credential`, `user-not-found`, `wrong-password`; protección contra enumeración activa por defecto | Bajo |
| `cloud_firestore` | No obtenida | Fuente remota | `data` | [C7]: `useFirestoreEmulator`, `Settings(persistenceEnabled: false)` | Bajo |
| `firebase_storage` | - | No se usa (plan Spark, Q-04) | - | Decisión del usuario; ver ADR 0005 | - |
| `sqflite` | No obtenida | SQLite local (ADR 0002) | `data/datasources/local`, `core/data/bd` | [C7]: `onConfigure` con `PRAGMA foreign_keys`, transacción con `txn` (usar `db` dentro provoca *deadlock*), `onCreate`/`onUpgrade` ya transaccionales | Bajo |
| `sqflite_common_ffi` | No obtenida (dev) | Pruebas de SQLite y migraciones | `test/` | [C7]: `sqfliteFfiInit`, `databaseFactoryFfi`, `inMemoryDatabasePath` | Bajo |
| `dio` | Rama **5.x** (guía "after Dio 5.0.0"; la versión exacta no se obtuvo) | OSRM y descarga de imágenes | `data/datasources/remote`, `core/data/red` | [C7]: `BaseOptions(connectTimeout, sendTimeout, receiveTimeout)`, `DioException.type` | Bajo |
| `flutter_map` | Rama **8.x, 8.2 o superior** (el repositorio está en `8.4.0-dev.1`; pide Dart 3.6 o superior y Flutter 3.27 o superior) | Mapa OSM y caché de teselas integrada | `presentation/adaptadores` (feature `rutas`) | [C7]: `TileLayer(userAgentPackageName)`, `NetworkTileProvider(cachingProvider, httpClient, abortObsoleteRequests)`, `BuiltInMapCachingProvider.getOrCreateInstance(maxCacheSize, overrideFreshAge, …)` | Bajo |
| `latlong2` | No obtenida | Tipo `LatLng` que exige la API de `flutter_map` | Solo el adaptador del mapa | [C7]: la instalación oficial es `flutter pub add flutter_map latlong2`. **No está en la lista de CLAUDE.md**: es el acompañante obligatorio y hay que aprobarlo | Bajo |
| `tflite_flutter` | No obtenida (doc "latest") | Inferencia local (ADR 0003) | `features/reconocimiento/data` | [C7]: `Interpreter.fromAsset`, `Interpreter.fromAddress`, `IsolateInterpreter.create(address:)`, `InterpreterOptions.threads`, `addDelegate`, `GpuDelegateV2` | Medio (librerías nativas, páginas de 16 KB [NV]) |
| `flutter_tts` | No obtenida | Narración (RF-05) | `presentation/adaptadores` | [C7]: `setLanguage`, `isLanguageAvailable`, `<queries>` con `TTS_SERVICE`. **`pause` en Android solo funciona con SDK 26 o superior** | Bajo-medio |
| `camera` | No obtenida | Fotogramas para la inferencia | `presentation/adaptadores` | [C7]: el ciclo de vida lo gestiona la app (`dispose` en `inactive`, reinicialización en `resumed`); NV21 en `camera_android` 0.10.7. NV21 en la implementación CameraX: [NV] | Medio |
| `geolocator` | No obtenida | Ubicación (RF-06 y RF-07) | `core/data/plataforma` | [C7]: `checkPermission`/`requestPermission`/`deniedForever`, `isLocationServiceEnabled`; **compileSdk 35** | Bajo |
| `permission_handler` | No obtenida | Permisos de cámara y ubicación | `core/data/plataforma` | [C7]: `isPermanentlyDenied` (en Android 11 o superior se activa tras la segunda denegación), `openAppSettings`, `shouldShowRequestRationale` | Bajo |
| `connectivity_plus` | **7.3.2** (la doc apunta a 7.3.2) | Disparar la sincronización | `core/data/plataforma` | [C7]: `List<ConnectivityResult>`, `hasConnectivity`. **No garantiza acceso a internet** | Bajo |
| `sensors_plus` | No obtenida | Giroscopio y magnetómetro (rumbo) | `core/data/plataforma` | [C7]: `magnetometerEvents(samplingPeriod:)`, `onError` obligatorio en Android | Bajo |
| `uuid` | No obtenida | Ids v4 en el cliente (S-10) | `core/data/plataforma` (puerto `GeneradorIds`) | [C7]: `Uuid().v4()` usa `CryptoRNG` por defecto | Bajo |
| `shared_preferences` | - | Preferencias simples | `data` | Está en CLAUDE.md. **No se añade hasta que haya una necesidad real** (no se identificó ninguna en el MVP) [Rec] | - |
| `mocktail` | No obtenida (dev) | Dobles de prueba sin generación de código | `test/` | [C7]: `Mock`, `Fake`, `when().thenAnswer`, `registerFallbackValue` | Bajo |
| `fake_cloud_firestore` | No obtenida (dev) | Pruebas de los datasources de Firestore | `test/` | [C7]: con reglas **solo** soporta operaciones sobre `DocumentReference`, sin timestamps. **No sirve para RNF-09**: las reglas se prueban con el emulador | Bajo |
| `integration_test` | SDK de Flutter | Flujo E2E del MVP | `integration_test/` | Parte del SDK [NV] | Bajo |
| `flutter_lints` | No obtenida (dev) | Lints | Raíz | [NV] | Bajo |
| `arcore_flutter_plus` | **No disponible en context7** | Candidata AR | `presentation/adaptadores` | [NV] completo | **Alto** |
| `ar_flutter_plugin_2` | **No disponible en context7** (solo el original `ar_flutter_plugin`) | Candidata AR | `presentation/adaptadores` | [NV]. La API del original sí se verificó [C7]: `ARView`, `ARSessionManager.dispose()`, `ARNode` GLB, anclas | **Alto** |
| `flutter_map_tile_caching` (FMTC) | - | Candidata de caché | - | [C7]: **licencia GPL-v3**; backend ObjectBox con binario de ejecución de código cerrado; orientado a descarga masiva | Descartada (2.3) |
| `flutter_map_cache` | **No disponible en context7** | Candidata de caché | - | [NV] | Plan B (2.3) |

Paquetes que hay que declarar si se usan directamente, aunque lleguen como transitivos [Rec]:
- `http`: para pasar a `NetworkTileProvider` un `httpClient` con 2 conexiones como máximo (RNF-20).
- `path`: para construir rutas de archivos.
- `path_provider`: solo si se adelanta la descarga de imágenes offline (S-12). Se propone dejarlo para después del MVP.

Restricciones de Android que aplican:

| Requisito | Valor | Evidencia |
|---|---|---|
| minSdk | 24 | ARCore lo exige para las funciones AR [C7]; S-16 [Doc] |
| compileSdk | 35 o superior (o lo que pidan FlutterFire y AGP en la Fase 0) | `geolocator` [C7] |
| Java | 17 | Flutter [C7] |
| Kotlin Gradle Plugin | 2.0.0 o superior (impuesto desde Flutter 3.44) | [C7] |
| AGP 9 / built-in Kotlin | Los plugins sin migrar pueden exigir `android.builtInKotlin=false` | [C7]. Afecta a los plugins AR antiguos: es un criterio del spike |
| ARCore | `<meta-data android:name="com.google.ar.core" android:value="optional"/>`, **sin** `uses-feature android.hardware.camera.ar` | [C7]. Revisar el manifiesto fusionado: un plugin podría declarar `required` |
| TTS | `<queries><intent><action android:name="android.intent.action.TTS_SERVICE"/></intent></queries>` | [C7] |
| Páginas de memoria de 16 KB | Las librerías nativas (ARCore/Sceneform, TFLite) deben estar alineadas | [NV]. Se comprueba en el spike |
| SQLite del sistema en API 24 | Versión 3.9.x: sin `UPSERT` (`ON CONFLICT DO UPDATE`), sin funciones de ventana y sin JSON1 garantizado | [NV]. Condiciona el SQL (sección 5) |

### 2.2 Decisión del paquete AR (ADR 0004 pendiente)

Hechos:
- Ninguna de las dos candidatas está en context7.
- Del `ar_flutter_plugin` original [C7] se sabe que el contenido son **nodos GLB/glTF** (`NodeType.webGLB`) colocados sobre anclas (`ARPlaneAnchor`), y que la sesión se libera con `ARSessionManager.dispose()`.
- El MVP necesita un **panel 2D con texto dinámico** anclado en la escena (P-10).

| Criterio | `arcore_flutter_plus` | `ar_flutter_plugin_2` |
|---|---|---|
| Plataforma | Solo Android/ARCore (encaja: iOS está fuera de alcance) [NV] | Android y iOS (la parte iOS no aporta) [NV] |
| Panel 2D dinámico | Hipótesis: hereda del original un nodo de imagen a partir de bytes PNG, lo que permite pasar un widget a imagen y anclarla [NV] | Solo GLB: un panel con texto dinámico exigiría generar un GLB o superponer una capa proyectada en 2D, ambas opciones complejas [C7 sobre el original] |
| Disponibilidad e instalación de ARCore | Hipótesis: métodos de comprobación heredados [NV] | Desconocido [NV] |
| Base nativa | Sceneform (archivado por Google) [NV] | Sceneform [NV] |
| Compatibilidad con Flutter 3.44, KGP 2 y AGP 8/9 | Desconocida [NV] | Desconocida [NV] |

**Recomendación [Rec]:** preferencia provisional por `arcore_flutter_plus`, porque su modelo de nodo-imagen resuelve el panel 2D de forma más simple. La decisión final sale del **Spike S1** y se registra en el **ADR 0004**. Si ninguna candidata pasa, se aplica el plan B de la sección 9.2.

### 2.3 Decisión de la caché de teselas

Hechos [C7]:
- `flutter_map` incluye desde la v8.2 `BuiltInMapCachingProvider`, activada por defecto en `NetworkTileProvider`.
- Respeta las cabeceras HTTP de frescura (a menos que se use `overrideFreshAge`) y solo guarda lo que se pide, es decir, las teselas vistas.
- Tiene tope de tamaño (`maxCacheSize`, 1 GB por defecto) y trabaja en isolates.
- `NetworkTileProvider` acepta un `httpClient` propio y aborta las peticiones obsoletas.
- FMTC es GPL-v3, usa un backend ObjectBox con binario cerrado y su función principal es la descarga masiva, que la política de OSM prohíbe.

| Opción | Pros | Contras |
|---|---|---|
| **Caché integrada de `flutter_map`** | Ninguna dependencia nueva; cumple "solo teselas vistas" y las cabeceras HTTP (enmienda del ADR 0001); la mantiene el mismo equipo que `flutter_map` | Falta comprobar si sirve teselas caducadas sin red [NV]; directorio de caché de la plataforma (el sistema puede limpiarlo) |
| `flutter_map_cache` | Plugin ligero (según conocimiento previo, se apoya en `dio_cache_interceptor`) [NV] | No verificable; dependencias extra |
| FMTC | Muy completo | GPL-v3 contamina la licencia de la app; ObjectBox; orientado a precarga |

**Recomendación [Rec]:** caché **integrada** con estas reglas:
- `maxCacheSize` = 200 MB (constante con nombre).
- **Sin** `overrideFreshAge`, para respetar las cabeceras.
- `userAgentPackageName` = el `applicationId` real.
- `httpClient` con `maxConnectionsPerHost = 2` (RNF-20).

Contradice la literalidad de CLAUDE.md (sección 2: "Una librería de caché… (`flutter_map_tile_caching` o `flutter_map_cache`)"). Hay que aprobarla y registrarla como **enmienda 2 del ADR 0001** (o como ADR 0005). Plan B: `flutter_map_cache`, si el Spike S3 demuestra que la integrada no muestra teselas cacheadas en modo avión.

---

## 3. Árbol de carpetas

Reglas de ubicación [Rec], coherentes con CLAUDE.md sección 3:
- Feature-first, con `domain/`, `data/` y `presentation/` dentro de cada feature.
- **Importaciones entre features:** solo de `domain/**` y de `presentation/viewmodels/*_dependencias.dart`, que es la API de DI de la feature. Nunca de `data/` ni de otras páginas o widgets.
- **Componentes Atomic compartidos** en `lib/core/ui/`. Los específicos de una feature se quedan en la feature.
- **Adaptadores de plataforma de `presentation`** (cámara, AR, TTS, mapa) en `presentation/adaptadores/`. Es la única carpeta de `presentation` que puede importar plugins.
- **Puertos transversales** (`Reloj`, `GeneradorIds`, `PermisosPuerto`, `SensorUbicacion`, `SensorOrientacion`, `MonitorConectividad`) en `lib/core/domain/puertos/`, con implementaciones en `lib/core/data/plataforma/`.

```
smart_tourism_ar/
├── pubspec.yaml / pubspec.lock (versionado) / analysis_options.yaml / .gitignore / .gitleaks.toml
├── .fvmrc (o equivalente)                  # versión de Flutter fijada [Rec]
├── assets/
│   ├── ml/
│   │   ├── modelo_atractivos.tflite        # ≤ 10 MB (RNF-05)
│   │   └── etiquetas.json                  # 03 §5.3
│   └── imagenes/                           # logo y placeholders (sin fotos de usuarios)
├── android/
│   ├── settings.gradle.kts                 # plugins: AGP, KGP ≥ 2.0, google-services
│   ├── gradle.properties                   # (android.builtInKotlin=false solo si el spike lo exige)
│   ├── key.properties                      # GITIGNORE (firma)
│   └── app/
│       ├── build.gradle.kts                # minSdk 24, compileSdk ≥ 35, Java 17, signingConfigs desde key.properties
│       ├── google-services.json            # GITIGNORE; en CI se toma de un secreto
│       ├── proguard-rules.pro              # reglas keep de TFLite/ARCore si se activa R8 (lo determina el spike)
│       └── src/
│           ├── main/AndroidManifest.xml    # CAMERA, FINE/COARSE_LOCATION, INTERNET; ARCore optional;
│           │                               # queries TTS_SERVICE; usesCleartextTraffic=false
│           ├── main/res/xml/network_security_config.xml
│           └── debug/AndroidManifest.xml   # tráfico en claro SOLO hacia 10.0.2.2 (emuladores Firebase)
├── firebase/
│   ├── firebase.json / .firebaserc         # alias de proyecto (no es secreto)
│   ├── firestore.rules / firestore.indexes.json
│   └── pruebas-reglas/                     # Node + @firebase/rules-unit-testing (RNF-09)
│       ├── package.json / package-lock.json
│       └── test/{usuarios,atractivos,visitas,favoritos,reconocimientos}.test.ts
├── tool/
│   ├── semilla/                            # script de siembra del catálogo (Admin SDK con ADC; sin claves en el repo)
│   │   ├── atractivos.json                 # 5 atractivos de Quito (contenido público)
│   │   └── sembrar.js
│   └── cobertura/verificar_cobertura.dart  # umbrales por capa a partir de lcov (RNF-15)
├── docs/ (existente) + docs/spikes/ + docs/04-dataset-modelo.md
├── .github/workflows/{ci.yml, release.yml}
├── lib/
│   ├── main.dart                           # Firebase.initializeApp() (Android, sin firebase_options.dart) y arranque
│   ├── app/
│   │   ├── app.dart                        # MaterialApp.router, tema y ProviderScope
│   │   ├── arranque.dart                   # construirApp(overrides): reutilizado por integration_test
│   │   ├── di/
│   │   │   ├── overrides_produccion.dart   # ÚNICO lugar que importa data/ y presentation/ a la vez
│   │   │   └── proveedores_infraestructura.dart # Database, Dio, FirebaseFirestore/Auth
│   │   ├── router/
│   │   │   ├── rutas.dart                  # constantes de path y nombre
│   │   │   ├── app_router.dart             # GoRouter, redirect, refreshListenable
│   │   │   └── shell_principal.dart        # ShellRoute + NavigationBar
│   │   └── tema/
│   │       ├── tema_app.dart               # ColorScheme.fromSeed, useMaterial3, temas de componentes
│   │       └── tokens.dart                 # espaciados, radios, duraciones, tamaño táctil 48 dp
│   ├── core/
│   │   ├── errors/{resultado.dart, failure.dart}           # Dart puro (03 §1)
│   │   ├── domain/
│   │   │   ├── value_objects/{coordenada.dart, pagina.dart}
│   │   │   └── puertos/{reloj.dart, generador_ids.dart, permisos_puerto.dart,
│   │   │              sensor_ubicacion.dart, sensor_orientacion.dart, monitor_conectividad.dart}
│   │   ├── data/
│   │   │   ├── bd/{base_datos_app.dart, esquema.dart, tablas.dart, migraciones.dart, fechas_sqlite.dart}
│   │   │   ├── red/{fabrica_dio.dart, interceptor_user_agent.dart, mapeo_errores_dio.dart}
│   │   │   ├── firebase/mapeo_errores_firebase.dart
│   │   │   └── plataforma/{reloj_sistema.dart, generador_ids_uuid.dart, permisos_handler.dart,
│   │   │                   sensor_ubicacion_geolocator.dart, sensor_orientacion_sensors_plus.dart,
│   │   │                   monitor_conectividad_plus.dart}
│   │   ├── hardware/coordinador_camara.dart # candado Dart puro: cámara XOR sesión AR
│   │   ├── logging/registro.dart           # logger estructurado con redacción de PII
│   │   ├── utils/{validadores.dart, haversine.dart}
│   │   └── ui/                             # Atomic Design compartido (sin Riverpod)
│   │       ├── atoms/{boton_primario.dart, icono_accion.dart, texto_estado.dart, indicador_carga.dart}
│   │       ├── molecules/{campo_formulario.dart, mensaje_error_recuperable.dart, insignia_pendiente.dart,
│   │       │              boton_icono_accesible.dart}
│   │       ├── organisms/{estado_vacio.dart, explicacion_permiso.dart, barra_busqueda.dart}
│   │       └── templates/{plantilla_formulario.dart, plantilla_lista.dart, plantilla_detalle.dart}
│   └── features/
│       ├── auth/
│       │   ├── domain/entities/usuario.dart
│       │   ├── domain/repositories/auth_repository.dart
│       │   ├── domain/usecases/{registrar_turista.dart, iniciar_sesion.dart, cerrar_sesion.dart, observar_sesion.dart}
│       │   ├── data/models/usuario_model.dart
│       │   ├── data/datasources/remote/{auth_remote_datasource.dart, usuario_firestore_datasource.dart}
│       │   ├── data/datasources/local/usuario_local_datasource.dart
│       │   ├── data/repositories/auth_repository_impl.dart
│       │   └── presentation/
│       │       ├── viewmodels/{auth_dependencias.dart, sesion_provider.dart,
│       │       │               login_viewmodel.dart, registro_viewmodel.dart, cierre_sesion_viewmodel.dart}
│       │       ├── pages/{login_page.dart, registro_page.dart}
│       │       └── organisms/{formulario_login.dart, formulario_registro.dart}
│       ├── atractivos/
│       │   ├── domain/entities/{atractivo_turistico.dart, imagen_atractivo.dart, contenido_ar.dart}
│       │   ├── domain/value_objects/{filtro_catalogo.dart, resumen_refresco.dart, atractivo_con_distancia.dart}
│       │   ├── domain/repositories/atractivo_repository.dart
│       │   ├── domain/usecases/{obtener_catalogo.dart, refrescar_catalogo.dart, obtener_atractivo.dart,
│       │   │                    listar_atractivos_cercanos.dart}
│       │   ├── data/models/{atractivo_model.dart, contenido_ar_model.dart}
│       │   ├── data/datasources/remote/atractivo_firestore_datasource.dart
│       │   ├── data/datasources/local/{atractivo_local_datasource.dart, metadatos_sync_local_datasource.dart}
│       │   ├── data/repositories/atractivo_repository_impl.dart
│       │   └── presentation/
│       │       ├── adaptadores/{servicio_ar.dart, servicio_ar_arcore.dart,     # contrato e implementación AR
│       │       │                narrador_voz.dart, narrador_voz_flutter_tts.dart,
│       │       │                capturador_widget_png.dart}                    # RepaintBoundary → PNG para el panel AR
│       │       ├── viewmodels/{atractivos_dependencias.dart, catalogo_viewmodel.dart, ficha_viewmodel.dart,
│       │       │               ar_viewmodel.dart, narracion_viewmodel.dart}
│       │       ├── pages/{catalogo_page.dart, ficha_page.dart, ar_page.dart}
│       │       ├── templates/{plantilla_ficha.dart, plantilla_ar.dart}
│       │       ├── organisms/{lista_atractivos.dart, panel_info_ar.dart, controles_narracion.dart,
│       │       │              seccion_ar_ficha.dart}
│       │       └── molecules/{tarjeta_atractivo.dart, dato_clave.dart}
│       ├── reconocimiento/
│       │   ├── domain/entities/reconocimiento.dart
│       │   ├── domain/value_objects/{fotograma_imagen.dart, prediccion_imagen.dart, configuracion_reconocimiento.dart,
│       │   │                         ventana_estabilidad.dart, resultado_reconocimiento.dart, evaluacion_fotograma.dart}
│       │   ├── domain/puertos/reconocedor_imagenes.dart
│       │   ├── domain/repositories/reconocimiento_repository.dart
│       │   ├── domain/usecases/reconocer_atractivo.dart
│       │   ├── data/models/{reconocimiento_model.dart, etiquetas_modelo.dart}
│       │   ├── data/reconocedor/{reconocedor_tflite.dart, trabajador_inferencia.dart,   # isolate
│       │   │                     preprocesador_yuv.dart}                              # Dart puro, probado en unidad
│       │   ├── data/datasources/local/reconocimiento_local_datasource.dart
│       │   ├── data/repositories/reconocimiento_repository_impl.dart
│       │   └── presentation/
│       │       ├── adaptadores/{camara_fotogramas.dart, camara_fotogramas_plugin.dart}
│       │       ├── viewmodels/{reconocimiento_dependencias.dart, reconocimiento_viewmodel.dart, reconocimiento_estado.dart}
│       │       ├── pages/reconocimiento_page.dart
│       │       └── organisms/{visor_camara.dart, indicador_reconocimiento.dart, opciones_sin_camara.dart}
│       ├── rutas/                          # incluye el mapa (RF-06) y las rutas (RF-07)
│       │   ├── domain/entities/ruta.dart
│       │   ├── domain/value_objects/solicitud_ruta.dart
│       │   ├── domain/repositories/ruta_repository.dart
│       │   ├── domain/usecases/calcular_ruta_a_atractivo.dart
│       │   ├── data/models/{ruta_model.dart, respuesta_osrm_model.dart}
│       │   ├── data/datasources/remote/{osrm_remote_datasource.dart, limitador_peticiones.dart}
│       │   ├── data/datasources/local/ruta_cache_local_datasource.dart
│       │   ├── data/repositories/ruta_repository_impl.dart
│       │   └── presentation/
│       │       ├── adaptadores/mapa_osm.dart        # ÚNICO archivo con flutter_map/latlong2 (incluye la caché)
│       │       ├── viewmodels/{rutas_dependencias.dart, mapa_viewmodel.dart, mapa_estado.dart}
│       │       ├── pages/mapa_page.dart
│       │       └── organisms/{resumen_ruta.dart, aviso_mapa_parcial.dart, indicador_rumbo.dart}
│       ├── visitas/
│       │   ├── domain/{entities/visita.dart, repositories/visita_repository.dart,
│       │   │          usecases/{registrar_visita.dart, listar_visitas.dart}, value_objects/resultado_registro_visita.dart}
│       │   ├── data/{models/visita_model.dart, datasources/local/visita_local_datasource.dart,
│       │   │        datasources/remote/visita_firestore_datasource.dart, repositories/visita_repository_impl.dart}
│       │   └── presentation/{viewmodels/{visitas_dependencias.dart, historial_visitas_viewmodel.dart,
│       │                     registrar_visita_viewmodel.dart}, pages/historial_visitas_page.dart,
│       │                     organisms/lista_visitas.dart}
│       ├── favoritos/
│       │   ├── domain/{entities/favorito.dart, repositories/favorito_repository.dart,
│       │   │          usecases/{alternar_favorito.dart, listar_favoritos.dart}}
│       │   ├── data/{models/favorito_model.dart, datasources/local/favorito_local_datasource.dart,
│       │   │        datasources/remote/favorito_firestore_datasource.dart, repositories/favorito_repository_impl.dart}
│       │   └── presentation/{viewmodels/{favoritos_dependencias.dart, favoritos_viewmodel.dart,
│       │                     estado_favorito_viewmodel.dart}, pages/favoritos_page.dart,
│       │                     molecules/boton_favorito.dart}
│       ├── sincronizacion/
│       │   ├── domain/{value_objects/{resumen_sincronizacion.dart, tipo_entidad_sync.dart},
│       │   │          repositories/sincronizacion_repository.dart,
│       │   │          usecases/{sincronizar_pendientes.dart, observar_pendientes.dart, reintentar_fallidas.dart}}
│       │   ├── data/{datasources/local/cola_sincronizacion_local_datasource.dart,
│       │   │        politica_reintentos.dart, sincronizador_pendientes.dart,          # despachadores por entidad
│       │   │        repositories/sincronizacion_repository_impl.dart}
│       │   └── presentation/viewmodels/{sincronizacion_dependencias.dart,
│       │                                 coordinador_sincronizacion_viewmodel.dart}  # ciclo de vida + conectividad
│       └── admin/                          # Posterior (RF-09, P-07)
│           ├── domain/usecases/{guardar_atractivo.dart, desactivar_atractivo.dart}
│           └── presentation/{viewmodels/…, pages/{admin_atractivos_page.dart, editar_atractivo_page.dart}, organisms/formulario_atractivo.dart}
├── test/
│   ├── arquitectura/imports_test.dart      # TC-116 (sección 7.2)
│   ├── consistencia/etiquetas_semilla_test.dart   # etiquetas.json ↔ tool/semilla/atractivos.json
│   ├── fakes/{reloj_fijo.dart, generador_ids_secuencial.dart, monitor_conectividad_fake.dart, permisos_fake.dart,
│   │          sensor_ubicacion_fake.dart, camara_fotogramas_fake.dart, reconocedor_fake.dart,
│   │          servicio_ar_fake.dart, narrador_voz_fake.dart}
│   ├── core/{errors, data/bd (migraciones_test.dart: TC-119), data/red, logging (TC-111), utils}/
│   └── features/<feature>/{domain, data, presentation}/ … (espejo de lib/)
└── integration_test/
    ├── flujo_mvp_test.dart                 # login → catálogo → reconocimiento (fakes) → ficha → ruta → visita/favorito
    ├── offline_test.dart                   # TC-013, TC-107, TC-026
    └── sincronizacion_test.dart            # TC-072 (emulador de Firestore)
```

Pages conectadas a ViewModels (solo las pages usan `ref.watch`/`ref.read`):

| Page | ViewModels | RF |
|---|---|---|
| `LoginPage`, `RegistroPage` | `LoginViewModel`, `RegistroViewModel` | RF-01 |
| `ShellPrincipal` (app) | `cierreSesionViewModel`, `observarPendientes` (insignia) | RF-01-E09, RF-08 |
| `CatalogoPage` | `CatalogoViewModel` | RF-02 |
| `FichaPage` | `FichaViewModel(id)`, `NarracionViewModel(id)`, `EstadoFavoritoViewModel(id)`, `RegistrarVisitaViewModel(id)` | RF-02, RF-04, RF-05, RF-08 |
| `ArPage` | `ArViewModel(id)`, `NarracionViewModel(id)` (la misma instancia que la ficha) | RF-04, RF-05 |
| `ReconocimientoPage` | `ReconocimientoViewModel` | RF-03 |
| `MapaPage` | `MapaViewModel` | RF-06, RF-07 |
| `HistorialVisitasPage`, `FavoritosPage` | `HistorialVisitasViewModel`, `FavoritosViewModel` | RF-08 |

---

## 4. Desacoplamiento de hardware, AR y TFLite

### 4.1 Contratos e implementaciones

| Contrato | Capa del contrato | Implementación | Doble de prueba |
|---|---|---|---|
| `ReconocedorImagenes` | `reconocimiento/domain/puertos` [Doc] | `ReconocedorTflite` (`data`, con isolate) | `ReconocedorFake` (secuencia de predicciones) |
| `PermisosPuerto`, `SensorUbicacion`, `SensorOrientacion`, `MonitorConectividad`, `Reloj`, `GeneradorIds` | `core/domain/puertos` | `core/data/plataforma/*` | `test/fakes/*` |
| `CamaraFotogramas` | `reconocimiento/presentation/adaptadores` [Doc] | `CamaraFotogramasPlugin` (`camera`) | `CamaraFotogramasFake` (fotogramas NV21 sintéticos) |
| `ServicioAr` | `atractivos/presentation/adaptadores` [Doc] | `ServicioArArcore` (paquete del ADR 0004) | `ServicioArFake(DisponibilidadAr)` |
| `NarradorVoz` | `atractivos/presentation/adaptadores` [Doc] | `NarradorVozFlutterTts` | `NarradorVozFake` |

`GeneradorIds` es un puerto nuevo [Rec]. Mantiene el dominio puro y hace deterministas los UUID en las pruebas de `RegistrarVisita` y `ReconocerAtractivo`. Su implementación usa `uuid` v4.

Ajuste propuesto al contrato de cámara (03 §6.8) [Rec]: se cambia el `Stream<FotogramaImagen>` por un modelo *pull*.

```dart
abstract class CamaraFotogramas {
  Future<Resultado<void>> abrir();                 // inicializa el controlador y el stream nativo
  Future<FotogramaImagen?> siguienteFotograma();   // copia SOLO el próximo fotograma pedido; null si está cerrada
  Widget construirVistaPrevia();                   // CameraPreview para la page
  Future<void> liberar();                          // stopImageStream + dispose; idempotente
}
```

Motivo (RNF-03/RNF-04): el *callback* nativo llega a la tasa de la cámara (unos 30 fps). Con un stream habría que copiar bytes en el isolate de UI en cada fotograma. Con *pull*, el *callback* descarta sin copiar salvo que haya una petición pendiente (un `Completer`). El ritmo de 2-5 fps lo impone el bucle del ViewModel.

### 4.2 Ciclo de vida de la cámara y de la sesión AR

- **`CoordinadorCamara`** (`core/hardware`, Dart puro): un candado asíncrono con dos dueños posibles, `camara` o `ar`. `abrir()` de la cámara y la creación de la vista AR esperan con `adquirir(dueño)` y liberan en `liberar`/`dispose`. La exclusión mutua es un requisito real del hardware [Doc], así que la abstracción está justificada.
- **Cámara:** `ReconocimientoPage` registra un `AppLifecycleListener` (o un `WidgetsBindingObserver`).
  - En `inactive`/`paused`: `vm.pausar()`, que detiene el bucle, hace `liberar()` de la cámara y suelta el candado.
  - En `resumed`: `vm.reanudar()` si la ruta sigue visible.
  - Esto coincide con la guía oficial de `camera` [C7]. `dispose()` del ViewModel (`ref.onDispose`) llama a `liberar()` y a `reconocedor.liberar()` (RF-03-E09, TC-028).
- **AR:** `ArPage` crea la vista AR solo tras `adquirir(ar)`. En `dispose`, llama a `ServicioAr.liberar()` (`sessionManager.dispose()` en la familia `ar_flutter_plugin` [C7]) y suelta el candado. El comportamiento en segundo plano (pausa de la sesión ARCore) es [NV] y es criterio del Spike S1.
- **TTS:** `NarracionViewModel(id)` es `autoDispose`. Mientras la ficha está en la pila sigue vivo y la `ArPage` lo comparte. Al salir de la ficha, `onDispose` llama a `detener()` (RF-05-E05).
- **Sensores:** `MapaViewModel` cancela la suscripción en `ref.onDispose`. El `ShellRoute` sin estado garantiza que la página oculta se destruye (RF-06-E07).

### 4.3 Inferencia fuera del hilo de UI

Diseño [Rec]:
1. `ReconocedorTflite.inicializar()` ocurre en el isolate principal, porque necesita `rootBundle`:
   - carga `etiquetas.json` y valida `versionModelo`, `entrada` y que el índice de `ninguno` coincida;
   - crea el intérprete con `Interpreter.fromAsset('assets/ml/modelo_atractivos.tflite', options: InterpreterOptions()..threads = 4)` [C7];
   - lanza un **isolate de trabajo de larga vida** (`Isolate.spawn`) y le pasa `interpreter.address`.
2. En el isolate de trabajo, `Interpreter.fromAddress(address)` [C7]. Es el mismo mecanismo que usa internamente `IsolateInterpreter` [C7].
3. Por cada petición: llegan los bytes NV21 como `TransferableTypedData` (sin copia). Después:
   - el preprocesado se hace **sin convertir el fotograma entero a RGB**: se muestrean solo 224×224 puntos con recorte central, rotación y conversión YUV a RGB por píxel muestreado, y se normaliza según `etiquetas.json`;
   - se ejecuta `interpreter.run`;
   - se devuelven al isolate principal los 2 mejores (`etiqueta`, `confianza`, `confianzaSegunda`) y la duración.
4. Solo hay una inferencia en curso a la vez. El ViewModel no pide otro fotograma hasta recibir respuesta y además respeta un intervalo mínimo de 300 ms (constante, unos 3 fps).
5. `liberar()` mata el isolate y cierra el intérprete.

Se descarta usar `IsolateInterpreter` solo para la inferencia, porque el preprocesado seguiría en el hilo de UI. El delegado GPU solo se usa si el benchmark lo exige: hay que crearlo y usarlo en el mismo hilo [NV], y con CPU y 4 hilos se espera cumplir RNF-01 en un Snapdragon 8 Gen 1 [NV].

`preprocesador_yuv.dart` es Dart puro y tiene pruebas unitarias con fotogramas sintéticos (colores conocidos, rotaciones, recorte). El Spike S2 compara la salida del pipeline con la de Teachable Machine sobre las mismas imágenes.

Instrumentación (RNF-01/RNF-03): `Timeline.startSync('inferencia')` y `Stopwatch` por fotograma. Con `--dart-define=BENCHMARK_RECONOCIMIENTO=true`, al llegar a 200 fotogramas se registran el p50 y el p95.

### 4.4 Flujo Reconocimiento → AR → vuelta a la cámara

```
/reconocimiento (ReconocimientoPage)
  1. Permiso de cámara (PermisosPuerto): explicación previa → solicitar → denegado/permanente → opciones (RF-03-E04/E05)
  2. coordinador.adquirir(camara) → camara.abrir() → reconocedor.inicializar() (si falla: ModeloNoDisponible, RF-03-E06)
  3. Bucle: f = await camara.siguienteFotograma(); eval = await reconocerAtractivo(f, ventana); esperar el intervalo
  4. Si eval es Reconocido: detener el bucle → await camara.liberar() → coordinador.liberar(camara)
     → context.go('/atractivos/{id}?reconocimientoId={rid}')     # go: la página de reconocimiento sale de la pila
/atractivos/:id (FichaPage)
  5. Muestra la ficha desde SQLite (RF-02-E04), narración y botones Visita/Favorito
  6. SeccionArFicha: ServicioAr.verificar() → disponible | requiereInstalacion | noSoportado (RF-04-E02/E03)
     Si viene de un reconocimiento y la AR está disponible: abre la AR automáticamente (query `reconocimientoId`) [Rec]
  7. context.push('/atractivos/{id}/ar')
/atractivos/:id/ar (ArPage)
  8. coordinador.adquirir(ar) → vista AR → panel: PanelInfoAr → capturador_widget_png → nodo imagen anclado
     (hit-test sobre un plano, o ancla a 1,5 m frente a la cámara si no hay plano en N s)
  9. Pérdida de seguimiento → se oculta el nodo y aparece "Mueve lentamente el dispositivo" (RF-04-E04)
  10. Atrás (pop) → dispose → ServicioAr.liberar() → coordinador.liberar(ar)
/atractivos/:id
  11. "Escanear otro" → context.go('/reconocimiento') → paso 2 (el candado garantiza que el AR ya liberó la cámara)
```

Rendimiento AR (RNF-22): el panel es una **imagen estática**, que se vuelve a generar solo si cambia el contenido. La capa HUD de Flutter sobre la vista nativa se reduce al mínimo (botones de narración con `Semantics`). El Spike S1 mide los fps con el HUD activo.

---

## 5. Estrategia offline-first SQLite/Firestore

### 5.1 Fuente de verdad por dato

| Dato | Fuente de verdad | Lectura | Escritura | Conflictos |
|---|---|---|---|---|
| Catálogo (`atractivo`, `atractivo_imagen`) | Firestore (servidor) | Siempre SQLite; refresco incremental | Solo admin, en línea, sin encolar (RF-09-E08) | Gana el servidor; upsert condicional por `version` |
| `usuario` (nombre, rol) | Firestore | SQLite cuando no hay conexión (RF-01-E07) | Al registrarse o iniciar sesión | Gana el servidor |
| `Visita`, `Reconocimiento` | Firestore como destino final; SQLite como *buffer* | SQLite | Local primero + cola | Solo inserción con UUID: no hay conflicto real |
| `Favorito` | Firestore; SQLite como *buffer* | SQLite | Local primero + cola | Gana la última escritura según `fechaUtc` (con la limitación del reloj del dispositivo [Doc]) |
| `ruta_cache` | SQLite (dato derivado) | SQLite cuando no hay conexión | Tras cada cálculo | La última sustituye a la anterior (`UNIQUE`) |

### 5.2 Decisiones y su justificación (concurrencia y atomicidad)

| Operación | Mecanismo | Por qué |
|---|---|---|
| Escritura de la entidad + encolado | **Una transacción SQLite corta** (`db.transaction((txn) …)`, siempre con `txn` [C7]) y sin red dentro | Atomicidad local: no puede haber cambio sin cola ni cola sin cambio [Doc 02 §4] |
| Visita con ventana de 24 h (RF-08-E04) | **Inserción condicional**: `INSERT INTO visita (...) SELECT ?,... WHERE NOT EXISTS (SELECT 1 FROM visita WHERE usuario_id=? AND atractivo_id=? AND fecha_utc > ?)`. Si no inserta filas, devuelve `YaRegistradaRecientemente` | La comprobación previa en el UseCase no es atómica frente a un doble toque, porque las esperas asíncronas se intercalan. Usa el índice `idx_visita_usuario_atractivo` |
| Marcar o desmarcar favorito | `INSERT OR IGNORE` por clave primaria `(usuario_id, atractivo_id)` / `DELETE` + cola en la misma transacción | Idempotente por clave primaria |
| Sustituir una operación encolada | **`DELETE` de la anterior + `INSERT` nueva (id `AUTOINCREMENT` nuevo)**, dentro de la transacción | Si la anterior estaba `en_proceso`, el sincronizador la borra con `WHERE id = idAnterior`: la nueva no se pierde |
| Reclamar una entrada | `UPDATE cola SET estado='en_proceso' WHERE id=? AND estado='pendiente'` (actualización condicional) + **un solo proceso de sincronización a la vez** (guarda en memoria con una marca de "volver a ejecutar") | Evita envíos dobles entre disparadores concurrentes (reconexión, primer plano, escritura) |
| Completar una entrada | `DELETE FROM cola WHERE id=? AND estado='en_proceso'` | Condicional: no borra una operación sustituida |
| Recuperación tras un cierre inesperado | Al arrancar: `UPDATE cola SET estado='pendiente' WHERE estado='en_proceso'` | Hay un solo proceso escritor |
| Upsert del catálogo | Por lote, en una transacción: `INSERT OR IGNORE` + `UPDATE … WHERE id=? AND version <= ?` + reemplazo de `atractivo_imagen` + **avance del cursor en la misma transacción** | No hay `UPSERT` en SQLite 3.9 (API 24) [NV]. **Nunca `INSERT OR REPLACE`** en `atractivo` ni en `usuario`: el `REPLACE` borra la fila y dispara `CASCADE`/`RESTRICT` sobre visitas y favoritos |
| Remoto: Visita o Reconocimiento | `doc(uuid).set(payload)` con un *payload* determinista leído de la cola (fechas en ms) | Reintento idempotente: las reglas aceptan `update` solo si `sinCambios()` [Doc 03 §3.3] |
| Remoto: Favorito | `runTransaction` con lectura previa y comprobación de vigencia tras el `get` (bandera activada por el timeout: una transacción vencida no escribe, H3). Para `crear`: `set` si el documento no existe **o** su `fechaUtc` es anterior a la del alta (un alta más nueva reemplaza; una baja antigua no puede borrar un alta más nueva, H1); si la remota es igual o posterior, no se escribe. Para `eliminar`: si el remoto tiene una `fechaUtc` posterior, la baja pierde y se alinea lo local **solo si la entrada de cola que la originó sigue `en_proceso`** (comprobado en la misma transacción SQLite, H2); si el alineamiento local falla se devuelve un fallo recuperable (no se silencia); si no, `delete` | Las reglas aceptan el reemplazo solo con una `fechaUtc` estrictamente posterior; un `set` ciego con fecha anterior fallaría con `permission-denied`, que es ambiguo. Sin transacción SQLite abierta |
| Remoto: edición de admin (RF-09-E07) | `runTransaction` que lee `version`; si no coincide con la esperada, `ConflictoFailure`; las reglas (`version == anterior + 1`) son la última barrera | Control optimista |
| Reintentos de la cola | `min(2 s × 2^intentos, 300 s)` + *jitter* de hasta el 20 %, máximo 8 intentos. Recuperables: `unavailable`, `deadline-exceeded`, `resource-exhausted`, `aborted`, `internal`, y desde H4 también `unauthenticated` y `failed-precondition`. `permission-denied`, `invalid-argument` y `Validacion` pasan a `fallida`; las `fallida` por autorización o por timeout (menos de 7 días) se reactivan **una vez por arranque/sesión** (p. ej. una visita con fecha adelantada que luego entra) y, ante un evento de red o al volver de segundo plano, las `fallida` por timeout y las `pendiente` con error de red o timeout vuelven a vencer ya (no las de cuota ni las de autorización). Sin red y `resource-exhausted` no gastan intentos (se reprograma y se corta la pasada; la cuota espera el máximo). Los timeouts se cuentan aparte (tope 8) y después cuentan como fallo normal, sin bloquear a las demás entradas (H15) [Doc RNF-08] | Acotados y solo para operaciones idempotentes |
| Reintentos de OSRM | Un único reintento tras 1 s, solo ante timeout o 5xx; ninguno ante 4xx ni 429 [Doc] | `GET` seguro |
| Timeouts de Firestore | `.timeout(10 s)` en cada llamada remota del sincronizador y del refresco | Con la persistencia desactivada, `set` puede quedar pendiente hasta la confirmación del servidor; el timeout lo acota |
| Persistencia de Firestore | `Settings(persistenceEnabled: false)` [C7] | Evita dos colas (la del SDK y la de SQLite), escrituras fantasma tras cerrar sesión y `await` que no terminan nunca sin red. SQLite es el requisito de offline (CLAUDE.md §9) |

Nivel de aislamiento: `sqflite` serializa las operaciones sobre una sola conexión (`singleInstance` [C7]), así que no hacen falta niveles de aislamiento adicionales.

### 5.3 Sincronización incremental del catálogo

1. Se lee `ultima_sync_catalogo_utc` (un instante del **servidor**, nunca del reloj del dispositivo).
2. Consulta: `where fechaActualizacionUtc >= (cursor − 2 min) orderBy fechaActualizacionUtc limit 100`. Dentro de la misma ejecución se pagina con `startAfterDocument(último)`, para no perder documentos con el mismo `request.time` (un *batch* de siembra los comparte). El margen de 2 min (constante) cubre las confirmaciones tardías. Los duplicados son inocuos gracias al upsert por `version`.
3. Cada lote se aplica en una transacción y el cursor avanza al máximo `fechaActualizacionUtc` del lote, en esa misma transacción.
4. Los inactivos (`activo=false`) se guardan como `activo=0`; el listado filtra `activo=1` (RF-02-E06).
5. Ante `SinConexion` o `TiempoAgotado`, se conserva la caché y se devuelve el fallo con la lista local ya mostrada (RF-02-E07).

Disparadores de sincronización de pendientes (S-13: solo en primer plano):
- arranque y vuelta a primer plano;
- `MonitorConectividad` que pasa de sin red a con red, recordando que no garantiza internet [C7];
- después de cada escritura local, si hay conexión;
- al vencer el próximo reintento pendiente: **un único temporizador** (cancelable) al menor `proximo_intento_utc` de la cola, con una espera mínima de 5 s que crece con un backoff global `min(5 s x 2^n, 300 s)` tras `n` pasadas seguidas sin enviar nada (se reinicia al enviar o ante un evento de sesión, red, escritura o primer plano); si falla la lectura de la cola o no hay red al vencer, se reprograma al suelo del backoff;
- la marca de "en curso" del disparador se activa antes de cualquier `await`; una petición que llega durante la tarea se atiende después, en serie (no se pierde ni se solapa); los cambios de transporte de red (wifi a datos móviles) también disparan (H5).

El `CoordinadorSincronizacionViewModel` vive en el shell, con `keepAlive`.

### 5.4 Cierre de sesión con operaciones pendientes (P-05)

Contrato propuesto: `CerrarSesion.call({bool descartarPendientes = false})` devuelve `Resultado<ResultadoCierreSesion>`, que es `SesionCerrada` o `HayPendientes(cantidad)`.

1. Si hay pendientes y hay conexión, se sincroniza con un tope de 15 s (constante).
2. Si siguen quedando pendientes y `descartarPendientes == false`, devuelve `HayPendientes(n)`. La UI muestra el diálogo con dos opciones: "Cancelar" o "Cerrar sesión y descartar n".
3. Para cerrar: se toma el candado de sincronización, se hace `signOut()` y después `DELETE FROM usuario WHERE id = ?` (el `CASCADE` borra visitas, favoritos, reconocimientos, `ruta_cache` y la cola) en una transacción. Se libera el candado.
4. **Limpieza defensiva:** al arrancar sin sesión y al iniciar sesión con otro uid, se borran las filas de `usuario` con un `id` distinto del actual. Cubre un cierre inesperado entre `signOut` y el borrado local.

### 5.5 Migraciones (sqflite y Firestore)

- **sqflite:**
  - `openDatabase(version: 1, onConfigure: PRAGMA foreign_keys = ON, onCreate, onUpgrade, onDowngrade: error controlado)`.
  - `onCreate`/`onUpgrade` ya corren en transacción: no se abre otra dentro [C7].
  - Una sentencia por `execute` [C7].
  - Una función `migrarDeNaN1` por versión, solo *expand*: columnas con `DEFAULT` o tablas nuevas. Para un cambio incompatible: tabla nueva, copia, verificación y renombrado en la misma transacción (03 §4.3).
  - Las tablas de caché se pueden regenerar; las de datos de usuario nunca se descartan.
  - Prueba obligatoria por migración: una base de la versión N con datos, migrada a N+1, sin pérdida (TC-119).
- **Rollback:** `onDowngrade` no está soportado, así que para el esquema solo hay **roll-forward** (versión corregida con un `versionCode` mayor).
- **Firestore:** los cambios de esquema son aditivos (campos nuevos opcionales; los clientes antiguos los ignoran). Las reglas se despliegan desde el repositorio tras pasar las pruebas del emulador. El rollback consiste en volver a desplegar las reglas de la etiqueta anterior.
- **Modelo TFLite:** va ligado a la versión de la app. `versionModelo` se guarda en cada `Reconocimiento`.

### 5.6 Contratos de API: ajustes propuestos a `docs/03`

| Contrato | Cambio | Motivo |
|---|---|---|
| `CamaraFotogramas` | Stream sustituido por `siguienteFotograma()` y `construirVistaPrevia()` | RNF-03/RNF-04 |
| `VisitaRepository.registrar` | Pasa a `registrar(Visita, {required DateTime ventanaDesdeUtc})` y devuelve `Resultado<bool>` (`false` si ya había una visita en la ventana) | Atomicidad de la ventana de 24 h |
| `CerrarSesion` | `call({bool descartarPendientes})` devuelve `ResultadoCierreSesion` | P-05 |
| Puerto nuevo `GeneradorIds` | `String nuevo()` | Dominio puro y determinismo en pruebas |
| `SincronizacionRepository` | Sin cambios; se añade el comportamiento descrito (candado único, recuperación de `en_proceso`) | - |

---

## 6. Inyección de dependencias, errores, navegación y tema

### 6.1 Composición con Riverpod (sin generación de código)

- **Capas que importan Riverpod:** solo `presentation` y `app`. `domain` y `data` no lo conocen; los constructores reciben sus dependencias.
- **`viewmodels/<feature>_dependencias.dart`** (en `presentation`):
  - providers de **contratos** sin implementación;
  - providers de **UseCases** compuestos a partir de ellos.

```dart
final atractivoRepositoryProvider = Provider<AtractivoRepository>(
  (ref) => throw UnimplementedError('Se sobrescribe en app/di'),
);
final obtenerCatalogoProvider = Provider<ObtenerCatalogo>(
  (ref) => ObtenerCatalogo(ref.watch(atractivoRepositoryProvider)),
);
```

- **`app/di/overrides_produccion.dart`:** crea los datasources y repositorios de `data` y devuelve la lista de `overrides` para el `ProviderScope`. Es el único archivo que conoce `data` y `presentation` a la vez (regla del diagrama 02 §5.1).
- **Pruebas:** `ProviderContainer.test(overrides: [...])` para los ViewModels y `ProviderScope(overrides:)` para los widgets [C7]. Una prueba de arranque comprueba que todos los providers de contratos se sobrescriben, para que no aparezca `UnimplementedError` en tiempo de ejecución.
- **ViewModels:** `Notifier`/`AsyncNotifier` con `.autoDispose`, y `family` por `atractivoId` en la ficha, la AR y la narración. La sintaxis exacta de `family` en Riverpod 3 se confirma en la Fase 0 [NV]. El estado inmutable usa clases `final`/`sealed` con `copyWith` manual (sin `freezed`).
- **Reintento automático de Riverpod 3:** desactivarlo de forma global con el parámetro `retry` del `ProviderScope`/`ProviderContainer`. El parámetro existe en `ProviderContainer` [C7]; la firma en `ProviderScope` es [NV]. Los repositorios ya devuelven `Resultado` y gestionan sus reintentos.
- **ViewModel y puertos:** un ViewModel puede depender de **puertos de dominio** (`PermisosPuerto`, `SensorUbicacion`) cuando no hay regla de negocio, sin un UseCase que solo los envuelva (KISS). Esto matiza CLAUDE.md §3 ("llama a UseCases") y hay que aprobarlo.

### 6.2 Manejo de errores

- `Resultado<T>`/`Failure` en `core/errors`, Dart puro (03 §1).
- `data` captura `FirebaseAuthException`, `FirebaseException`, `DioException`, `DatabaseException` y `PlatformException` y los traduce con `mapeo_errores_*.dart`.
- Ninguna excepción cruza hacia `domain`.
- El ViewModel convierte el `Failure` en un estado de UI con un mensaje apto para el usuario (`Failure.mensaje`), sin detalles internos. Las excepciones inesperadas se registran sin datos personales.
- Captura global: `PlatformDispatcher.instance.onError` y `FlutterError.onError` hacia `Registro`, en modo de fallo seguro.

### 6.3 Navegación con GoRouter

| Ruta (constante) | Nombre | Acceso |
|---|---|---|
| `/login`, `/registro` | `login`, `registro` | Solo sin sesión |
| `/catalogo` (shell) | `catalogo` | Turista o admin |
| `/atractivos/:id` | `ficha` (query `reconocimientoId`) | Turista o admin |
| `/atractivos/:id/ar` | `ar` | Turista o admin, fuera del shell |
| `/reconocimiento` | `reconocimiento` | Turista o admin, fuera del shell (cámara a pantalla completa) |
| `/mapa` (shell) | `mapa` (query `destino`) | Turista o admin |
| `/mis-lugares/visitas`, `/mis-lugares/favoritos` (shell) | `visitas`, `favoritos` | Turista o admin |
| `/admin/atractivos[/:id]` | `admin…` | Solo rol `administrador` (Posterior) |

- `redirect` denegado por defecto: lista blanca de rutas públicas (`/login`, `/registro`). Sin sesión, a `/login`. Con sesión en una ruta pública, a `/catalogo`. Si la ruta es de admin y el rol no es `administrador`, a `/catalogo`. Las reglas de Firestore son la autoridad real (RF-09-E04).
- `refreshListenable`: un `ValueNotifier<Usuario?>` alimentado por `ObservarSesion`.
- `ShellRoute` **sin estado** con `NavigationBar` (Catálogo, Mapa, Mis lugares) y un FAB "Escanear". Las páginas ocultas se destruyen, lo que libera los sensores.
- Solo se pasan ids por path y query, nunca objetos en `extra` (CLAUDE.md §5).

### 6.4 Tema Material 3

- `ThemeData(useMaterial3: true, colorScheme: ColorScheme.fromSeed(seedColor: kColorSemilla))`, tipografía M3 y temas de componentes (botones, tarjetas, `NavigationBar`).
- `tokens.dart` reúne espaciados, radios, duraciones y `kAreaTactilMinima = 48`.
- Prohibido usar colores o estilos fijos en los widgets: siempre `Theme.of(context)`. Una prueba de widgets verifica contraste y área táctil (RNF-12).

---

## 7. Seguridad, privacidad y calidad

### 7.1 Seguridad y privacidad aplicadas

| Área | Medida |
|---|---|
| Reglas | Se despliega `firebase/firestore.rules` (única fuente; 03 §3.3 solo lo resume) (sin `storage.rules`: no se usa Storage): denegado por defecto, propietario por `uid`, admin por `get()`, validación de campos y `version`. Cada regla tiene pruebas en el emulador (TC-078, TC-083, TC-085, TC-109). |
| Secretos | Van en `.gitignore`: `google-services.json`, `key.properties`, `*.jks`/`*.keystore`, credenciales de servicio. **No se usa `firebase_options.dart`** [Rec]: en Android, `Firebase.initializeApp()` lee la configuración del plugin `google-services`. La clave de API se restringe por paquete y SHA-1. gitleaks se ejecuta en CI (RNF-10) |
| Transporte | `usesCleartextTraffic=false` y `network_security_config`. El tráfico en claro solo está permitido hacia `10.0.2.2`, en el manifiesto de *debug* (emuladores) |
| Permisos | Se piden en el momento de uso, con explicación previa (organism `ExplicacionPermiso`). Se gestionan la denegación y la denegación permanente con `openAppSettings` [C7]. Sin ubicación en segundo plano |
| Datos personales (RNF-11) | Las imágenes de la cámara se procesan en memoria y nunca se guardan. No se registran correos, tokens, uid ni coordenadas exactas. El origen en `ruta_cache` se redondea a 3 decimales y los puntos iniciales de la geometría a menos de ~110 m del origen no se guardan (M-3). SQLite no guarda el correo. El manifiesto desactiva las copias de seguridad y la transferencia de datos (`allowBackup=false`, `fullBackupContent=false`, `dataExtractionRules`; M-2) |
| Logs | `Registro` aplica redacción por lista negra sobre el nombre normalizado (minúsculas, sin `_`, `-` ni tildes; `ñ` a `n`) recorriendo cualquier mapa o colección anidada: se redacta si CONTIENE `token`, `correo`, `mail`, `contras`, `password`, `latitud`, `longitud`, `coordenada`, `geometria`, `payload`, `usuarioid` u `origen`, o si es exactamente `lat`, `lon`, `lng`, `uid` o `nombre`; no tiene `toString` de entidades con PII. Prueba TC-111 |
| Entradas | Validadores de dominio (correo, longitud, rangos de coordenadas). Las respuestas de OSRM y Firestore se validan en los Models (`DatosInvalidosFailure`) |
| Enumeración de cuentas | Mensaje único "Correo o contraseña incorrectos" (RF-01-E05). Firebase ya lo favorece con la protección contra enumeración [C7] |

Modelo de amenazas breve:

| Amenaza | Vector | Mitigación | Riesgo residual |
|---|---|---|---|
| Escalada de rol | El cliente escribe `rol` | Reglas: creación con `turista` y `rol` inmutable (pruebas con `setDoc`, `merge`, `deleteField` y lotes); el primer admin se asigna por consola **por UID: restablecimiento de contraseña enviado desde la consola y completado por la persona, comprobación de `emailVerified` con Admin SDK o `firebase auth:export` y promoción de ese UID, no por un correo escrito a mano** (procedimiento en 03 §3.3). `email_verified` aún no es exigido por las reglas (pendiente) | Bajo |
| Acceso a datos ajenos | Ruta `usuarios/{otro}` | `esPropietario` en todas las subcolecciones | Bajo |
| Cliente manipulado que edita el catálogo | APK modificado | Reglas `esAdmin` + validación de campos | Bajo |
| Abuso de la cuota de Firebase | Clave extraída del APK | Restricción por SHA-1; App Check queda para después (Play Integrity con distribución fuera de Play: [NV]) | Medio, aceptado en el MVP |
| Fuga de ubicación | Logs o caché | Redacción, redondeo y envío del origen solo a OSRM | Bajo |
| Teselas vistas revelan zonas de interés | Caché en el disco de la app | Almacenamiento privado; borrado opcional al cerrar sesión con `destroy(deleteCache: true)` [C7] | Bajo, aceptado |
| Bloqueo por abuso de OSM/OSRM | Exceso de peticiones | User-Agent, 1 petición/s o menos, 2 conexiones, sin precarga (RNF-20) | Medio (servicio sin garantías) |

### 7.2 Calidad: lints y reglas de capas

`analysis_options.yaml` [Rec]:
- `include: package:flutter_lints/flutter.yaml`;
- `analyzer.language: strict-casts / strict-inference / strict-raw-types: true`;
- `errors` con `invalid_annotation_target` y avisos tratados como errores en CI (`flutter analyze --fatal-infos`);
- reglas extra: `avoid_print`, `prefer_final_locals`, `prefer_const_constructors`, `always_declare_return_types`, `unawaited_futures`, `discarded_futures`, `cancel_subscriptions`, `close_sinks`, `avoid_dynamic_calls`, `use_build_context_synchronously`, `prefer_single_quotes`, `require_trailing_commas`, `directives_ordering`, `avoid_relative_lib_imports`, `always_use_package_imports`.

El analizador de Dart no tiene una regla nativa de longitud de función ni de complejidad ciclomática [NV]; DCM es comercial. Los límites de CLAUDE.md §15 se controlan en revisión y con un script sencillo opcional.

**Prueba de arquitectura** `test/arquitectura/imports_test.dart` (Dart puro con `dart:io`; TC-116, RNF-16). Recorre `lib/**.dart`, extrae los `import` y aplica estas reglas:

| Origen (segmento de ruta) | Prohibido importar |
|---|---|
| `/domain/`, `core/errors/` | `package:flutter/`, `firebase_*`, `cloud_firestore`, `sqflite`, `dio`, `tflite_flutter`, `camera`, `geolocator`, `permission_handler`, `connectivity_plus`, `sensors_plus`, `uuid`, `flutter_riverpod`, `flutter_map`, `flutter_tts`, el paquete AR; también `/data/` y `/presentation/` |
| `/data/` | `/presentation/`, `flutter_riverpod`, `app/` |
| `/presentation/` (salvo `adaptadores/`) | `/data/`, y cualquier plugin de plataforma o integración |
| `presentation/{atoms,molecules,organisms,templates}/` y `core/ui/` | `flutter_riverpod`, `/usecases/`, `/viewmodels/` |
| `features/X/**` | `features/Y/data/**`, y `features/Y/presentation/**` salvo `viewmodels/*_dependencias.dart` |
| Solo `app/di/` | Puede importar `/data/` y `/presentation/` a la vez |

### 7.3 Estrategia de pruebas y cobertura (RNF-15)

| Nivel | Herramientas | Qué se prueba | TC de la matriz |
|---|---|---|---|
| Dominio | `test` (Dart puro), fakes de puertos | UseCases: umbral, `ninguno`, margen y ventana de N; 24 h; Haversine; validadores; favorito alternado | TC-020/021/022/027, 061, 054, 073, 074, 082, 084, 087, 014 |
| Datos | `mocktail`, `sqflite_common_ffi` en memoria, `fake_cloud_firestore` (solo datasources), Dio con `HttpClientAdapter` simulado | Repositorios, transacciones, cola, backoff con `Reloj` simulado, conflictos, migraciones, mapeo de errores, User-Agent y limitador | TC-001/002/005/006/009/010/011/015/016/025/060/062-065/070/071/075/076/077/079/086/108/111/118/119/120 |
| ViewModels | `ProviderContainer.test` + overrides | Estados y transiciones (diagrama 02 §6), liberación de recursos | TC-040/041/042/051/052/053 |
| Widgets | `flutter_test`, `ProviderScope(overrides)`, `meetsGuideline` | Atoms/molecules/organisms clave, pages, `redirect`, ciclo de vida de los adaptadores con fakes, accesibilidad | TC-003/008/012/023/024/028/031/034/035/043/044/050/056/112 |
| Reglas | Emulador de Firebase + `@firebase/rules-unit-testing` (Node) | 100 % de los casos de 03 §3.3/3.4 | TC-078/080/081/083/085/109 |
| Integración | `integration_test` + `app/arranque.dart` con overrides (cámara, reconocedor, AR y OSRM simulados) + emulador de Auth/Firestore | Flujo del MVP, modo offline, sincronización | TC-004/007/013/026/072/107/114 |
| Manual en el K50 Gaming y en un dispositivo sin ARCore | DevTools, Perfetto, `adb`, `apksigner` | Rendimiento, AR, TTS sin red, mapa sin red, tamaño, arranque | TC-030/032/033/045/055/101-106/110/113/117/121/122 |

Cobertura: `flutter test --coverage` y después `dart run tool/cobertura/verificar_cobertura.dart`, que agrupa `lcov.info` por segmento:
- `/domain/`: 90 % o más;
- `/data/`: 80 % o más;
- `/viewmodels/`: 80 % o más;
- global: 70 % o más.

El job de CI falla si no se alcanza (TC-115). Prohibido excluir archivos para subir la cobertura, salvo los generados (no hay ninguno).

### 7.4 Observabilidad

- `Registro` estructurado en `core/logging`, sobre `dart:developer`, sin dependencias nuevas. Campos: `evento`, `feature`, `idCorrelacion`, `duracionMs`, `resultado`, `codigoFailure`.
- Hay un `idCorrelacion` por ejecución de sincronización, por sesión de reconocimiento y por cálculo de ruta.
- Métricas locales: contadores del resumen de sincronización (enviadas, pendientes, fallidas) y benchmark de inferencia (p50/p95) en modo profile con la bandera `BENCHMARK_RECONOCIMIENTO`.
- Trazas: `Timeline` en inferencia, generación del PNG del panel y refresco del catálogo, visibles en DevTools/Perfetto (RNF-03/RNF-22).
- Alertas: no hay backend propio en el MVP. Se propone una alerta de presupuesto o uso en la consola de Firebase si se usa el plan Blaze. La telemetría remota (Crashlytics) queda para después del MVP y necesita una dependencia nueva con justificación.

---

## 8. CI/CD y entrega (nivel de plano)

`ci.yml` (en cada PR y en `main`):
1. `checkout` y Flutter fijado (`.fvmrc` o `flutter-version` explícito), Java 17.
2. `flutter pub get --enforce-lockfile` [NV, conocimiento previo de Dart 3]. Hace reproducible la instalación con `pubspec.lock` (RNF-21).
3. `dart format --output=none --set-exit-if-changed .`
4. `flutter analyze --fatal-infos`
5. `flutter test --coverage` (incluye la prueba de arquitectura y la de consistencia de etiquetas) y después el verificador de cobertura.
6. Job `reglas`: Node, `firebase emulators:exec` y `npm test` en `firebase/pruebas-reglas` (RNF-09).
7. Job `secretos`: gitleaks sobre todo el historial (RNF-10).
8. Job `build-debug`: `flutter build apk --debug` (comprueba Gradle y los plugins AR).

`integracion.yml` (nocturno o en `main`): emulador Android + emuladores de Firebase + `flutter test integration_test`. Antes de cada *release* también se ejecuta en el K50 Gaming y se adjunta el informe.

`release.yml` (en etiqueta `vX.Y.Z`):
1. Se escriben `key.properties` y el keystore desde secretos de GitHub (keystore en base64) y `google-services.json` desde un secreto. Se borran al terminar. El workflow debe **exigir** `key.properties` (fallar si falta) y no pasar nunca `permitirFirmaDebug` (I-4: Gradle solo muestra una advertencia si está activa).
2. `flutter build apk --release` con `versionCode` creciente.
3. `apksigner verify --print-certs` (el certificado debe ser el de release, no el de debug) y `--analyze-size` (RNF-05).
4. Distribución con `firebase appdistribution:distribute` (Firebase CLI). La autenticación usa Workload Identity Federation o una cuenta de servicio con el mínimo privilegio guardada como secreto [Rec].
5. Se publican los artefactos, el informe de tamaño y el hash del APK.

- **Rollback de distribución:** Android no permite instalar una versión inferior. El rollback es **roll-forward**: recompilar la etiqueta anterior con un `versionCode` mayor. Las reglas se revierten desplegando la etiqueta previa.
- **Backups y RPO/RTO:** el catálogo es reproducible con `tool/semilla` (RTO del catálogo = tiempo de ejecutar el script). Para visitas y favoritos se hace una exportación manual de Firestore antes de cada demostración (requiere el plan Blaze, Q-04). Objetivos de la demostración (Q-06): **RPO ≤ 24 h y RTO ≤ 1 h**.

---

## 9. Plan de implementación

### 9.1 Spikes previos (Fase 0, en paralelo)

| Spike | Qué se hace | Éxito | Fracaso → plan B |
|---|---|---|---|
| **S1 AR** (bloquea la Fase 5) | Proyecto mínimo con Flutter 3.44 o superior, una rama por candidata | H1: compila en *release* con KGP 2 y AGP actual (si hace falta, con `android.builtInKotlin=false`). H2: el manifiesto fusionado queda en `optional` y la app se instala y abre en un dispositivo sin ARCore. H3: comprobación de disponibilidad e instalación (RF-04-E02/E03). H4: nodo con imagen PNG dinámica anclado (P-10). H5: estado de seguimiento observable (RF-04-E04). H6: 30 fps o más durante 60 s con HUD (RNF-22). H7: `dispose` libera la cámara y después `camera` reabre sin error, 10 ciclos seguidos. H8: pasa a segundo plano y vuelve sin cierres. H9: alineación de librerías nativas a 16 KB [NV]. H10: impacto en el tamaño del APK | Si falla H4 o H5 en ambas: (B1) *fork* vendorizado del mejor candidato como dependencia local (`packages/`) con parches de Gradle, y ADR. (B2) Si falla H1 o H7 en ambas: AR "por sensores" (preview de `camera` + capa orientada con GPS y brújula), lo que se **aparta de RF-04 (ARCore)** y necesita aprobación y ADR. (B3) Siempre existe la ficha sin AR (RF-04-E02) |
| **S2 TFLite** (bloquea la Fase 4) | Modelo provisional de Teachable Machine + `preprocesador_yuv` + isolate, en el K50 | p95 de preprocesado + inferencia < 300 ms en 200 fotogramas (RNF-01). Preview a 30 fps o más sin *jank* > 100 ms a 3 fps de análisis (RNF-03). Coincidencia top-1 de al menos el 95 % entre la salida de Dart y la de TM sobre 20 imágenes, lo que valida la normalización (S-09). `.tflite` de 10 MB o menos. NV21 disponible en la implementación de cámara por defecto | Si la latencia falla: GPU delegate con el intérprete creado en el isolate de trabajo, o resolución de cámara menor. Si la coincidencia falla: revisar la normalización y la rotación. Si no hay NV21: YUV420 de 3 planos |
| **S3 Caché de teselas** (bloquea la Fase 6) | `flutter_map` 8.2 o superior con la caché integrada | Las teselas vistas se muestran en modo avión tras reiniciar la app. El User-Agent con el `applicationId` aparece en la petición. 2 conexiones como máximo. El tope de tamaño se respeta | `flutter_map_cache` (verificar licencia y mantenimiento) con un ADR |
| **S4 OSRM a pie** (bloquea la Fase 6) | `GET` de prueba al demo (`/route/v1/foot/...` y `/driving/`) y a la alternativa que se encuentre | Una respuesta `Ok` con perfil a pie y una duración coherente con caminar | 03 §5.1 indica que el demo solo atiende coche: perfil `enCoche` en la demo, o un servicio alternativo con perfil a pie (por verificar) con ADR. No bloquea el resto del MVP |

### 9.2 Fases e hitos

| Fase | Contenido | Depende de | Criterios de aceptación (RF/RNF/TC) |
|---|---|---|---|
| **F0 Andamiaje** | `flutter create` con el `applicationId` aprobado; Gradle (minSdk 24, Java 17, KGP 2); manifiesto; `analysis_options`; prueba de arquitectura; `core/errors`; tema; router vacío; CI de calidad y de secretos; spikes S1-S4 | Respuesta a la pregunta Q-01 | CI en verde; TC-116 en verde; informes de spike en `docs/spikes/`; ADR 0004 y 0005 redactados |
| **F1 Núcleo de datos** | Entidades y value objects; puertos; `base_datos_app` v1 (DDL 03 §4.1 + índices); `Registro`; fakes | F0 | TC-119 (restricciones y migración de prueba), TC-111; dominio con 90 % de cobertura o más |
| **F2 Auth + reglas** | RF-01 completo; `redirect`; `firestore.rules` con su suite; siembra en el emulador | F1 | TC-001…009, TC-078, TC-083, TC-109 (parcial) |
| **F3 Catálogo + ficha + voz** | RF-02, RF-05; script de semilla; `NarradorVoz` | F2 | TC-010…016, TC-040…045, TC-107; RNF-07 (ficha en 500 ms o menos) |
| **F4 Reconocimiento** | RF-03 con el pipeline del S2 y el modelo definitivo (dataset documentado, RNF-17) | F3, S2 | TC-020…028, TC-101, TC-103, TC-104, TC-117 |
| **F5 AR** | RF-04 con el paquete del ADR 0004; `CoordinadorCamara` | F4, S1 | TC-030…035, TC-122, TC-114 (sin ARCore) |
| **F6 Mapa y rutas** | RF-06, RF-07; caché de teselas; limitador y User-Agent; uso mínimo de `SensorOrientacion` (indicador de rumbo, pendiente de la pregunta Q-05) | F3, S3, S4 | TC-050…056, TC-060…065, TC-118, TC-120 |
| **F7 Visitas, favoritos y sincronización** | RF-08; cola; sincronizador; cierre de sesión (P-05) | F3 (puede empezar en paralelo a F4-F6) | TC-070…079, TC-108, TC-009 (con pendientes) |
| **F8 Cierre del MVP** | E2E, RNF en el dispositivo, `release.yml`, App Distribution | F2-F7 | TC-004/007/013/026/072/102/105/106/110/113/114/115/121; DoD de CLAUDE.md §13 |
| **F9 Admin (Posterior)** | RF-09 | F8 | TC-080…087 |

Orden recomendado: F0 → F1 → F2 → F3. Después **F4 y F7 en paralelo**, luego F5 y F6, y finalmente F8.

Reparto entre `backend-builder` y `frontend-builder` sin pisarse archivos:

| Dueño | Archivos |
|---|---|
| `backend-builder` | `lib/core/{errors,domain,data,logging,utils,hardware}`, `lib/features/*/domain/**`, `lib/features/*/data/**`, `lib/app/di/**`, `firebase/**`, `tool/**`, `test/core/**`, `test/features/*/{domain,data}/**`, `test/arquitectura/**`, `test/consistencia/**` |
| `frontend-builder` | `lib/core/ui/**`, `lib/app/{app.dart,router/**,tema/**}`, `lib/features/*/presentation/**` (incluye `adaptadores/` y `*_dependencias.dart`), `test/features/*/presentation/**`, `integration_test/**` |
| Compartido (se edita en secuencia) | `pubspec.yaml`/`pubspec.lock` (lo edita solo el orquestador al inicio de cada fase), `android/**` (F0, una sola persona), `test/fakes/**` (`backend-builder` hace los fakes de puertos de dominio; `frontend-builder` los de adaptadores, en archivos separados) |

Protocolo por feature:
1. `backend-builder` escribe y **congela** `domain/` (entidades, contratos y UseCases con sus pruebas).
2. Después, en paralelo: `backend-builder` hace `data/` y `frontend-builder` hace `presentation/` contra los contratos, con fakes.
3. `backend-builder` integra en `app/di/overrides_produccion.dart`.

Archivos a crear, en orden: F0 `pubspec`/`android`/`analysis_options`/CI → F1 `core/errors`, `core/domain`, `core/data/bd`, `core/logging`, `test/fakes` → F2 `features/auth/**`, `app/router`, `firebase/*.rules` → F3 `features/atractivos/**`, `tool/semilla` → F4 `features/reconocimiento/**`, `assets/ml/*` → F7 `features/{visitas,favoritos,sincronizacion}/**` → F5 adaptadores AR, `ar_page` → F6 `features/rutas/**` → F8 `integration_test/**`, `release.yml`.

---

## 10. Riesgos y ADR

| # | Riesgo | Prob. | Impacto | Mitigación |
|---|---|---|---|---|
| R-01 | Ningún plugin AR compila con Flutter 3.44, KGP 2 y AGP actual, o no soporta el panel 2D | Alta | Alto (RF-04, componente innovador) | Spike S1 temprano; planes B1 a B3; ficha sin AR siempre disponible |
| R-02 | Sceneform archivado y librerías nativas sin alinear a 16 KB [NV] | Media | Alto en dispositivos con Android 15 o superior y páginas de 16 KB | H9 del spike; documentar los dispositivos compatibles; *fork* vendorizado |
| R-03 | Latencia o precisión del modelo insuficientes (RNF-01, RNF-17) | Media | Alto | S2; dataset con la clase `ninguno` rica; calibrar umbral y margen como constantes |
| R-04 | El demo de OSRM no tiene perfil a pie o deja de estar disponible | Alta (03 §5.1) | Medio | S4; degradación con un mensaje claro; `ruta_cache`; ADR de proveedor |
| R-05 | Firebase Storage exige el plan Blaze | - | - | **Resuelto:** plan Spark sin Storage; imágenes como assets o URL (ADR 0005) |
| R-06 | APK universal de más de 80 MB por las librerías nativas de 3 ABI (RNF-05) | Media | Bajo | Medir en el S1/S2; distribuir con `--split-per-abi` o `--target-platform android-arm64` si se aprueba |
| R-07 | Uso de `REPLACE` o `UPSERT` en SQLite que borra en cascada o falla en API 24 | Media | Alto (pérdida de datos) | Regla de la sección 5.2; revisión de código; pruebas con FK activas |
| R-08 | Pérdida de operaciones de la cola por carreras | Baja | Alto | Reclamo y borrado condicionales, reemplazo con un id nuevo y candado único (TC-108) |
| R-09 | Fugas de cámara o sensores que provocan cierres o batería alta | Media | Medio | `CoordinadorCamara`, `onDispose`, `ShellRoute` sin estado, TC-028/035/056 |
| R-10 | Dependencia del reloj del dispositivo en la regla de última escritura de favoritos | Baja | Bajo | Limitación aceptada y documentada [Doc] |

ADR que hay que escribir:

| ADR | Título | Contexto breve |
|---|---|---|
| 0004 | Paquete de realidad aumentada | Resultado del S1, elección entre `arcore_flutter_plus` y `ar_flutter_plugin_2`, técnica del panel 2D, plan B y riesgos de Sceneform y 16 KB |
| (enmienda 2 del ADR 0001, hecha) | Caché de teselas integrada de `flutter_map` | Se aparta de CLAUDE.md §2 (que pedía una librería); motivos: KISS, licencia GPL de FMTC y política de OSM |
| 0005 | Plan Spark sin Firebase Storage | Decisión Q-04; imágenes como assets o URL https en Firestore; consecuencias para RF-09 |
| 0006 | Sincronización offline y persistencia de Firestore desactivada | Cola, semántica de reemplazo, gana la última escritura en favoritos, cursor del servidor con solape, cierre de sesión con pendientes |
| 0007 | Composición de DI con Riverpod sin generación de código y reglas de imports entre features | Patrón de providers sin implementación sobrescritos en `app/di`; API pública de cada feature (`*_dependencias.dart`) |
| 0008 (condicional) | Proveedor de rutas a pie | Solo si el S4 demuestra que el demo no sirve |

---

## 11. Inconsistencias, vacíos y preguntas

### 11.1 Inconsistencias y vacíos

| ID | Ubicación | Hallazgo | Recomendación |
|---|---|---|---|
| A-01 | CLAUDE.md §2 (fila "Caché de teselas"); 01 §9.2 P-03 | Exige una librería, pero `flutter_map` 8.2 o superior ya trae caché [C7] | Usar la caché integrada; actualizar CLAUDE.md y el ADR 0001 (sección 2.3) |
| A-02 | 03 §5.1 frente a 01 P-11 | 03 dice que el demo solo atiende coche; P-11 fija el perfil a pie como principal | Spike S4 y ADR 0008 si hace falta |
| A-03 | 03 §6.8 `CamaraFotogramas` | Un stream continuo copia bytes en la UI a unos 30 fps | Contrato *pull* (sección 4.1) |
| A-04 | 03 §6.9 `CerrarSesion` | La firma `call()` no recoge P-05 | `call({descartarPendientes})` con un resultado tipado (sección 5.4) |
| A-05 | 03 §6.5 `VisitaRepository.registrar` | La ventana de 24 h no es atómica | Inserción condicional (sección 5.2) |
| A-06 | 03 §4 / 02 §2 | No avisa de los límites de SQLite 3.9 (API 24) ni del peligro de `REPLACE` con FK | Añadir notas a 03 §4 [NV en la versión de SQLite] |
| A-07 | 02 §2 ("una nueva operación sustituye a la anterior") | Semántica ambigua cuando la anterior está `en_proceso` | Borrado + inserción con un id nuevo y borrado condicional |
| A-08 | CLAUDE.md §9 | No dice si la persistencia de Firestore se desactiva | Desactivarla (ADR 0006) |
| A-09 | 03 §3.3 (`sinCambios`) frente a 02 §4 | Un `set` de favorito sobre un documento existente con otra fecha queda denegado y da un `permission-denied` ambiguo | `runTransaction` con lectura previa (sección 5.2) |
| A-10 | 03 §3.1 (paginación incremental) | `>` con `limit` puede perder documentos con el mismo timestamp (los *batch* comparten `request.time`) | `startAfterDocument` dentro de la ejecución + `>=` con solape |
| A-11 | CLAUDE.md §11 | Solo menciona `google-services.json`; `flutterfire configure` genera `firebase_options.dart` con la clave | No usar `firebase_options.dart` en Android, o tratarlo como secreto |
| A-12 | 01 RF-05-E02 frente a S-16 | `pause` de `flutter_tts` solo funciona con SDK 26 o superior [C7]; el minSdk es 24 | En API 24-25, "Pausar" se degrada a "Detener" con un aviso; anotarlo en RF-05 |
| A-13 | CLAUDE.md §2 (sensores) frente a 01 | Giroscopio y magnetómetro están en el stack, pero ningún RF los usa | Uso mínimo: indicador de rumbo hacia el atractivo en el mapa o la ficha (pregunta Q-05) |
| A-14 | CLAUDE.md §3 ("ViewModel… llama a UseCases") | Envolver puertos sin lógica (permisos, ubicación) en UseCases es ceremonia | Permitir puertos de dominio en los ViewModels (sección 6.1) |
| A-15 | CLAUDE.md §3 (árbol) / 03 §6.8 | No define dónde viven los puertos transversales ni los adaptadores de `presentation` | `core/domain/puertos`, `core/data/plataforma`, `presentation/adaptadores` |
| A-16 | 01 S-12 | La descarga de imágenes offline necesita `path_provider`, que no está aprobado | Dejarla para después del MVP o aprobar `path_provider` |
| A-17 | CLAUDE.md §2 | Falta `latlong2`, que exige la API de `flutter_map` [C7] | Aprobarlo como acompañante |
| A-18 | 02 §6 / 01 RF-03-E01 | La AR aparece "dentro" de la ficha | Ruta AR propia que se abre desde la ficha (sección 4.4) |
| A-19 | 03 §5.2 | El `applicationId` está pendiente y lo necesitan el User-Agent, Firebase y la firma | Pregunta bloqueante Q-01 |
| A-20 | RNF-09 | Añade Node y `@firebase/rules-unit-testing` al repositorio y a CI | Aceptarlo (`firebase/pruebas-reglas`) |

### 11.2 Preguntas para el usuario

**Bloqueantes:**
- **Q-01** (bloquea la F0): ¿cuál es el `applicationId` definitivo (por ejemplo `ec.edu.<institución>.smarttourismar`)? ¿Y qué contacto del equipo va en el User-Agent (sin datos personales de usuarios)?
- **Q-02:** ¿aprueba usar la caché integrada de `flutter_map` en lugar de una librería (A-01) y actualizar CLAUDE.md y el ADR 0001?
  **Decisión: aprobada.** Se usa la caché integrada de `flutter_map` 8.2 o superior. FMTC se descarta (GPL-v3, orientada a descarga masiva). El spike S3 lo verifica y `flutter_map_cache` queda como plan B. CLAUDE.md y el ADR 0001 (enmienda 2) actualizados.
- **Q-03:** ¿aprueba el plan B de AR y el orden B1 → B2? B2 se aparta de ARCore y de RF-04.
  **Decisión: aprobado el orden B1 → B2, con una condición:** B2 no se activa sin aprobación explícita del usuario tras el resultado del spike S1. S1 se limita a 2-3 días. B3 (ficha sin AR) siempre está disponible.

**No bloqueantes:**
- **Q-04:** ¿qué plan de Firebase se usará (Spark o Blaze)? Afecta a Storage.
  **Decisión: Spark** (gratuito, sin tarjeta). Solo Firebase Auth y Cloud Firestore; sin Storage. Las imágenes de los 5 atractivos van como assets locales o URL https públicas en Firestore. RF-09 (Posterior) gestiona esas URL. ADR 0005.
- **Q-05:** ¿se hace un uso mínimo del giroscopio y el magnetómetro (indicador de rumbo) para cubrir el enunciado?
  **Decisión: sí.** Indicador de rumbo hacia el atractivo en el mapa o la ficha, con el magnetómetro (`indicador_rumbo`, F6). Reflejado en RF-06-E08 (TC-057).
- **Q-06:** ¿hay objetivos de RPO/RTO o expectativas de backup para la demostración?
  **Decisión:** RPO ≤ 24 h y RTO ≤ 1 h; el catálogo se repone con `tool/semilla`; exportación manual de Firestore antes de la demostración.
- **Q-07:** ¿se acepta distribuir un APK solo arm64 si el universal supera 80 MB (RNF-05)?
  **Decisión: sí.** Se distribuye un APK `arm64-v8a` si el universal supera 80 MB. El segundo dispositivo de RNF-13 debe ser arm64.

**Q-01 resuelta:** `applicationId` = `ec.edu.espe.smarttourismar`; `User-Agent` = `SmartTourismAR/0.1 (+https://github.com/cmacuna7/smart_tourism_ar)`.

---

## Qué aprobar

Antes de implementar, el usuario debe aprobar:

1. **El nivel de riesgo ALTO** y el arranque con la Fase 0 y los spikes S1 a S4, con sus criterios de éxito y fracaso (sección 9.1).
2. **D-01, el paquete AR:** spike comparativo con preferencia provisional por `arcore_flutter_plus`, ADR 0004 tras el spike, y los planes B1/B2 (B2 se aparta de ARCore).
3. **D-02, la caché de teselas integrada de `flutter_map`:** se aparta de CLAUDE.md §2 y requiere actualizar CLAUDE.md y una enmienda del ADR 0001 o un ADR 0005.
4. **Dependencias nuevas:** `latlong2` (obligatoria con `flutter_map`), `http` (solo para limitar conexiones de teselas), `mocktail` (dev), `fake_cloud_firestore` (dev), `flutter_lints` (dev); Node para las pruebas de reglas. `path_provider` queda para después del MVP.
5. **D-03 y D-04:** Riverpod sin generación de código; providers de contratos sobrescritos en `app/di`; API pública de cada feature en `*_dependencias.dart`; prueba de arquitectura con las reglas de la sección 7.2.
6. **D-05:** persistencia de Firestore desactivada (ADR 0006).
7. **Ajustes de contratos en `docs/03`** (sección 5.6): cámara *pull*, `VisitaRepository.registrar` condicional, `CerrarSesion` con resultado tipado y el puerto `GeneradorIds`.
8. **Que los ViewModels puedan usar puertos de dominio** sin UseCase cuando no hay lógica de negocio (A-14).
9. **D-07 y D-08:** AR como ruta propia y `ShellRoute` sin estado.
10. **Sin `firebase_options.dart`** en Android (A-11) y degradación de "Pausar" en API 24-25 (A-12).
11. **Respuesta a Q-01** (`applicationId` y contacto del User-Agent), necesaria para empezar la Fase 0.

---

## Resultado de la aprobación

El usuario aprobó el plano completo («apruebo el resto» de los 11 puntos): dependencias nuevas (`latlong2`, `http`, `mocktail`, `fake_cloud_firestore`, `flutter_lints` y Node), Riverpod sin generación de código, ajustes de contratos en `docs/03` (aplicados), persistencia local de Firestore desactivada, `firebase_options.dart` fuera de Android y ViewModels con puertos directos. Q-01 y Q-04 resueltas (secciones 11.2 y ADR 0005). Fase 0 autorizada.

---

## Cierre de la Fase 1: revisiones y pendientes para la Fase 2

Revisiones aplicadas a la Fase 1 (clean-code-reviewer, concurrency-auditor en dos ciclos, QA): sin hallazgos Críticos ni Altos abiertos. 720 pruebas en verde, formato y `flutter analyze --fatal-infos` limpios.

Pendientes que deben resolverse al empezar o durante la Fase 2 (hallazgos N1 a N9 de la re-auditoría de concurrencia):

| ID | Severidad | Qué hacer | Cuándo |
|---|---|---|---|
| N1 | Baja | En `SincronizadorPendientes.sincronizar`, si una escritura de la cola lanza tras reclamar, poner `_recuperado = false` y relanzar, para que la fila `en_proceso` se recupere en la siguiente pasada. Con prueba | Inicio de F2 |
| N2 | Baja (Media con segundo plano) | `iniciar()` no debe ejecutarse mientras hay una pasada en curso (`if (_ejecutando) return`); el sincronizador es un único provider (singleton). Con WorkManager habría que usar un "lease" | Inicio de F2 |
| N3 | Media | `marcar` debe usar `max(ahora, fechaUltimaBaja + 1 ms)`; definir la regla de última escritura del servidor (mejor con tiempo del servidor o contador por entidad) | Diseño de F2 |
| N4 | Media | Cursor remoto compuesto `(fechaActualizacionUtc, id)` en `AtractivoRemoteDataSource`, no solo `despuesDeId` | Diseño de F2 |
| N5 | Media | Filtrar documentos remotos con `validarAtractivo` antes de `aplicarLote` (un documento inválido bloquea el refresco); exigir fechas UTC en el mapeo remoto o capturar `ArgumentError` | F2 |
| N6 | Baja | `CerrarSesion`: bandera de timeout vencido para no llamar a `sincronizarPendientes` tras el tope | Opcional |
| N7 | Baja | Leer atractivo e imágenes dentro de una transacción de lectura | Opcional |
| N8 | Baja | Cursor de reanudación `(fecha, id)` si un refresco se corta por el tope de lotes | Opcional |
| N9 | Baja | Documentar en el contrato de `DespachadorRemoto` que no debe llamar a `esperarFin()` | F2 |

Notas operativas:
- La v1 de SQLite se endureció sin subir de versión: las bases creadas antes en emuladores o dispositivos de desarrollo conservan el DDL antiguo. Hay que borrar los datos de la app.
- Falta validar en el dispositivo de referencia (Android API 24+): versión de SQLite, `changes()` dentro de transacción y `onUpgrade` transaccional.
- El despachador remoto de F2 debe ser idempotente (id del cliente).
- Spikes S1 (AR), S2 (TFLite) y S3 (caché de teselas) siguen pendientes del Xiaomi Redmi K50 Gaming.

## Deuda técnica registrada (UI de autenticación)

- **Dependencia features -> app (M-b):** las pages de `features/auth/presentation` importan `Rutas` (`lib/app/router/rutas.dart`) y los providers de puertos (`app/di/puertos_dependencias.dart`) viven en `app/`. No rompe las reglas de `test/arquitectura`, pero invierte la dirección natural. Candidato: mover `Rutas` y los providers de puertos a `core/` cuando se cree la segunda feature con UI. No se refactoriza ahora.
- `sesionProvider` vive en `features/auth/presentation/viewmodels/sesion_dependencias.dart` (el nombre es de DI por la regla de importación entre features). Renombrarlo es opcional.
- Pérdida de la ruta original al redirigir a `/login` (sin parámetro `from`).
- El disparador de sincronización sigue abriendo su propia suscripción a `observarSesion()` (la UI usa `sesionProvider`).

## Fase 3: catálogo, ficha y narración por voz (implementada)

Ajustes frente al plano original (estructura real de `lib/features/atractivos/presentation/`):

- **ViewModels** (`Notifier` con estado `sealed`, sin generación de código): `CatalogoViewModel` (`catalogoViewModelProvider`, `autoDispose`), `FichaViewModel(id)` y `NarracionViewModel(id)` (`NotifierProvider.autoDispose.family`; en Riverpod 3 el id llega por el constructor del notifier). El catálogo lee de SQLite primero y refresca después en segundo plano; los fallos del refresco no tocan la lista y solo dejan un aviso (`AvisoCatalogo`). El estado guarda las entidades del dominio y el texto de la búsqueda, sin duplicar campos.
- **Piezas más simples que el plano:** no hay `lista_atractivos`, `plantilla_ficha`, `dato_clave` ni `seccion_ar_ficha` (esta última llega con la AR). Existen `TarjetaAtractivo`, `ControlesNarracion`, `ContenidoFicha` y `AccionesProximas` (organismos de la feature) y, compartidos en `core/ui`: `ImagenConMarcador`, `BotonCircular`, `EtiquetaPildora`, `CampoBusqueda`, `AvisoInformativo`, `FilaIconoTexto`, `ListaPuntos`, `EstadoConAccion` y `PlantillaCabeceraHoja`.
- **`NarradorVoz`** (`presentation/adaptadores/`): el contrato de `docs/03` cambia en tres puntos. (1) `hablar` devuelve `FalloNarracion?` (`sinVoz`, `sinMotor`, `fallo`) en lugar de `Resultado<void>`, porque el motivo decide el mensaje y `Failure` es de dominio. (2) Se añaden `reanudar()` y `liberar()`. (3) Se añade `admitePausa()` (A-12). `NarradorVozFake` vive en `test/fakes/` como indicaba el plano.
- **A-12 (pausa en API 24-25):** `flutter_tts` 4.2.5 no ofrece el nivel de API y no hay `device_info_plus` aprobado. El adaptador lo lee con `getprop ro.build.version.sdk` (`Process.run`, timeout de 2 s, sin dependencias nuevas). Si no se puede leer, se asume sin pausa: "Pausar" detiene y avisa. Ver riesgo R-F3-1.
- **Un solo motor de voz:** hay una narración activa a la vez; los `NarracionViewModel(id)` comparten el motor (ver dartdoc de `narradorVozProvider`). `hablar` ignora la llamada si el narrador se liberó durante la preparación y no cachea el resultado "sin voz" (se reintenta si el usuario instala la voz).
- **Ciclo de vida de la voz (RF-05-E05):** `narradorVozProvider` es `Provider.autoDispose` sin implementación (se sobrescribe en `app/di/overrides_produccion.dart` con `NarradorVozFlutterTts`, que se libera al desecharse). `NarracionViewModel` lo observa; al desecharse cancela su suscripción y llama a `detener()`. `FichaPage` lo mantiene vivo mientras está en la pila; la futura `ArPage` usará `narracionViewModelProvider(id)` con el mismo id para compartir la instancia.
- **Navegación:** ruta con nombre `atractivo` (`/atractivo/:id`) fuera de la barra, protegida por defecto (no está en `Rutas.publicas`). Las pages de la feature no importan `go_router` ni `app/`: reciben callbacks (`alAbrirAtractivo`, `alVolver`, `alIrAlCatalogo`) que cablean `InicioPage` y el router. Un id mal formado, inexistente o inactivo muestra "no encontrado".
- **Android:** `<queries>` con `android.intent.action.TTS_SERVICE` en el manifiesto (C7).
- **Dependencia nueva:** `flutter_tts` 4.2.5 (aprobada en CLAUDE.md §2).

Riesgos y pendientes de la fase: R-F3-1 (detección del SDK con `getprop`; alternativa recomendada `device_info_plus`, requiere aprobación); el orden por cercanía queda fuera hasta la Fase 6 (falta el flujo de permiso de ubicación con explicación previa, CLAUDE.md §10); la primera ejecución en producción necesita que la caché tenga datos (siembra o refresco remoto) y no hay aún una precarga de la semilla en `app/di`.
