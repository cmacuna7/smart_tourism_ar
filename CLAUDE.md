# Smart Tourism AR

Guía turística con realidad aumentada e inteligencia artificial. Reconoce atractivos turísticos, monumentos y lugares históricos con la cámara del dispositivo y muestra información cultural, histórica y turística (AR + voz).

Fuente de requisitos: `docs/Proyectos finales de Desarrollo de Aplicaciones Móviles 2026 A.pdf` (Proyecto 1). Las reglas de este archivo son **obligatorias**. Complementan las reglas globales de `~/.claude/CLAUDE.md` y nunca las relajan.

## 1. Stack obligatorio

| Componente | Tecnología |
|---|---|
| Framework / lenguaje | Flutter + Dart |
| Navegación | GoRouter (no `Navigator` imperativo salvo diálogos y bottom sheets) |
| Diseño de UI | Atomic Design + Material Design 3 (`useMaterial3: true`) |
| Estado | Riverpod, sin generación de código (no se usan `riverpod_generator` ni `build_runner`); no Provider ni otros |
| Patrón de presentación | MVVM |
| Arquitectura | Clean Architecture en 3 capas estrictas |
| Pruebas | Unitarias, de widgets y de integración |
| Control de versiones | Git + GitHub |
| Despliegue | APK Android firmado + Firebase App Distribution |

## 2. Persistencia e integraciones

| Necesidad | Tecnología |
|---|---|
| Autenticación | Firebase Auth |
| Base de datos remota | Cloud Firestore |
| Imágenes de los atractivos | Assets locales empaquetados o URL https públicas en Firestore. **Firebase Storage no se usa** (plan Spark, ADR 0005) |
| Modo offline y caché de atractivos | SQLite con `sqflite` (ADR 0002; no usar Drift ni mezclar) |
| Preferencias simples | SharedPreferences |
| APIs externas (turística opcional, rutas OSRM) | Dio, con timeouts explícitos (el reconocimiento es local, no usa Dio) |
| Narración por voz | `flutter_tts` |
| Mapas y rutas | OpenStreetMap con `flutter_map` + OSRM/API gratuita de rutas, con caché de teselas (ADR 0001; no usar Google Maps) |
| Realidad aumentada | ARCore / AR Flutter (integración compatible con Flutter) |
| Reconocimiento de imágenes | Modelo local TensorFlow Lite (`tflite_flutter`, entrenado con Teachable Machine) embebido en la app, offline (ADR 0003) |
| Sensores | Cámara, GPS, giroscopio, magnetómetro |
| Soporte de hardware y utilidades | `camera`, `geolocator`, `sensors_plus`, `permission_handler`, `connectivity_plus`, `uuid` (aprobadas; ver `docs/01-requisitos.md` P-03) |
| Caché de teselas | Caché integrada de `flutter_map` (8.2 o superior), solo teselas vistas y sin precarga masiva; sin librería adicional. `flutter_map_cache` es el plan B si falla el spike S3. FMTC descartada (GPL-v3, descarga masiva) |
| Plan de Firebase | Spark (gratuito, sin tarjeta): solo Auth y Firestore, sin Storage ni Cloud Functions. Persistencia local de Firestore desactivada (`persistenceEnabled: false`); el offline lo resuelve SQLite |
| Complementos aprobados | `latlong2` (obligatorio con `flutter_map`) y `http` (solo para limitar las conexiones de teselas) |
| Herramientas de pruebas y calidad (dev) | `mocktail`, `fake_cloud_firestore`, `sqflite_common_ffi`, `integration_test`, `flutter_lints`; Node con `@firebase/rules-unit-testing` para las reglas |
| Paquete AR | Pendiente de un spike técnico y un ADR 0004 (candidatas: `arcore_flutter_plus`, `ar_flutter_plugin_2`) |

Reglas:
- Ninguna librería de integración se usa fuera de `data` (o de adaptadores en `presentation` para cámara, AR y TTS). `domain` nunca las ve.
- Cualquier dependencia nueva fuera de esta lista requiere justificación y, si es difícil de revertir, un ADR corto en `docs/adr/`.
- Versiones fijadas con `pubspec.lock` versionado.

Decisiones técnicas ya tomadas (ADR en `docs/adr/`; no se reabren sin un nuevo ADR):
- [0001](docs/adr/0001-mapas-openstreetmap-flutter-map.md): mapas con OpenStreetMap (`flutter_map` + OSRM).
- [0002](docs/adr/0002-persistencia-local-sqflite.md): SQLite con `sqflite`.
- [0003](docs/adr/0003-reconocimiento-tflite-local.md): reconocimiento con modelo TFLite local (clase extra "ninguno" y umbral de confianza).
- [0005](docs/adr/0005-plan-spark-sin-storage.md): plan Spark de Firebase, sin Storage; imágenes como assets o URL.

## 3. Arquitectura: Clean Architecture en 3 capas estrictas

Regla de dependencias: `presentation → domain ← data`. `domain` no depende de nada.

### `domain` (Dart puro)
- **Entities**, **UseCases** y **Repository Contracts** (clases abstractas).
- **Prohibido** importar `flutter/*`, `firebase_*`, `cloud_firestore`, `sqflite`, `drift`, `dio` o cualquier paquete de plataforma.
- Un UseCase = una acción de negocio (`call()`), con una sola responsabilidad.
- Errores del dominio como tipos propios (`Failure` / resultado tipado); las excepciones de librerías se traducen en `data`.

### `data`
- **Models** (DTO con `fromJson/toJson`, `fromFirestore`, `toMap` de SQLite) que extienden o mapean a las Entities.
- **DataSources**: `remote` (Firestore, Dio, Auth) y `local` (SQLite, SharedPreferences). Cada DataSource hace una sola cosa.
- **Repository Implementations** de los contratos de `domain`. Aquí se decide remoto vs. local y se sincroniza la caché.
- Las excepciones de librerías se capturan aquí y se convierten en `Failure`.

### `presentation` (MVVM + Riverpod)
- **View**: widgets sin lógica de negocio.
- **ViewModel**: `Notifier` / `AsyncNotifier` de Riverpod que expone un estado inmutable y llama a UseCases. Puede usar directamente puertos de `domain` (permisos, ubicación, conectividad) cuando no hay lógica de negocio que justifique un UseCase. No conoce `data`.
- La inyección de dependencias (providers de DataSources, repositorios y UseCases) se declara en una capa de composición, no dentro de `domain`.
- La UI nunca llama directamente a Firebase, SQLite ni Dio.

### Estructura de carpetas (feature-first dentro de cada capa)

```
lib/
├── main.dart
├── app/                      # MaterialApp.router, tema M3, GoRouter, DI global
├── core/                     # errores (Failure), utilidades, constantes (sin lógica de negocio)
└── features/
    └── <feature>/            # auth, atractivos, reconocimiento, rutas, visitas, favoritos, admin
        ├── domain/
        │   ├── entities/
        │   ├── repositories/   # contratos
        │   └── usecases/
        ├── data/
        │   ├── models/
        │   ├── datasources/    # remote/ y local/
        │   └── repositories/   # implementaciones
        └── presentation/
            ├── viewmodels/     # providers + notifiers Riverpod + estados
            ├── pages/
            ├── templates/
            ├── organisms/
            ├── molecules/
            └── atoms/
```

Los componentes de Atomic Design compartidos entre features viven en `lib/core/ui/` (atoms, molecules, organisms, templates). Una pieza específica de una feature se queda en la feature.

## 4. Atomic Design y Material Design 3

- Niveles: `atoms` → `molecules` → `organisms` → `templates` → `pages`. Un nivel solo compone niveles inferiores.
- `atoms`/`molecules`/`organisms`/`templates` son tontos: reciben datos y callbacks por parámetros, sin Riverpod ni UseCases. Solo las `pages` se conectan al ViewModel.
- Tema centralizado (`ColorScheme.fromSeed`, tipografía y componentes M3). Prohibidos colores, tamaños y textos de estilo hardcodeados en widgets; usa `Theme.of(context)` y constantes con nombre.
- Accesibilidad: `Semantics` en elementos críticos del flujo AR, contraste suficiente y áreas táctiles mínimas de 48 dp.

## 5. Navegación (GoRouter)

- Un único `GoRouter` en `app/`, rutas con nombre y constantes de path.
- `redirect` según el estado de autenticación (Riverpod). Rutas protegidas denegadas por defecto.
- Parámetros por path/query (ids), nunca objetos de dominio completos en `extra` para flujos que deban sobrevivir a un reinicio.

## 6. Entidades obligatorias

`Usuario`, `AtractivoTuristico`, `Reconocimiento`, `Ruta`, `Visita`, `Favorito`.

| Entidad | Rol |
|---|---|
| `Usuario` | Turista autenticado (y rol administrador para gestionar información turística). |
| `AtractivoTuristico` | Lugar/monumento: nombre, descripción histórica y cultural, coordenadas, imágenes, contenido AR y texto a narrar. |
| `Reconocimiento` | Resultado de identificar un atractivo con la cámara: atractivo detectado, confianza, fecha (UTC), usuario. |
| `Ruta` | Trayecto hacia un atractivo identificado: origen, destino, distancia y duración estimada. |
| `Visita` | Registro de un atractivo visitado por un usuario, con fecha (UTC). |
| `Favorito` | Relación usuario–atractivo marcada como favorita. |

Las Entities son inmutables y viven en `domain`. Los Models de `data` las mapean; nunca se exponen Models a `presentation`.

## 7. Funcionalidades (referencia del enunciado)

1. Registro y autenticación de turistas (Firebase Auth).
2. Catálogo de atractivos turísticos.
3. Reconocimiento de lugares mediante imágenes.
4. Información contextual en realidad aumentada.
5. Narración histórica por voz (`flutter_tts`).
6. Geolocalización de atractivos.
7. Generación de rutas hacia los lugares identificados.
8. Registro de lugares visitados y favoritos.
9. Administración de información turística.

Componente innovador: reconocimiento visual de atractivos con visualización contextual de información turística.

## 8. Alcance mínimo del MVP

- Reconocimiento **funcional** de **3 a 5 atractivos turísticos reales**, seleccionados de antemano (documentar la lista y sus imágenes de referencia en `docs/`).
- **Soporte offline básico en SQLite**: el catálogo de atractivos (datos y, al menos, la información necesaria para narración e información) se cachea localmente. La app debe abrir el catálogo y mostrar la ficha de un atractivo sin conexión.
- Flujo mínimo de punta a punta: login → catálogo → cámara/reconocimiento → ficha con AR y voz → ruta → registrar visita/favorito.
- Todo lo fuera de este alcance es secundario hasta que el MVP funcione.

## 9. Offline y sincronización

- Política: lectura **offline-first** del catálogo (SQLite como fuente local; Firestore como fuente remota). El repositorio decide y actualiza la caché.
- Firestore con persistencia propia no sustituye a SQLite: SQLite es el requisito de modo offline.
- Sin conexión, las funciones que dependen de red (rutas, API externas, login inicial) degradan con un mensaje claro, sin fallar.
- Esquema SQLite versionado con migraciones compatibles hacia atrás. Restricciones (`PRIMARY KEY`, `UNIQUE`, `FOREIGN KEY`) también en la base local.

## 10. Hardware y permisos

- Permisos (cámara, ubicación) solicitados en el momento de uso, con explicación previa y manejo de denegación y de "no volver a preguntar".
- Cancelar suscripciones a sensores y liberar cámara/sesión AR en `dispose` o al salir de la pantalla.
- Los sensores (GPS, giroscopio, magnetómetro) se abstraen detrás de contratos para poder simularlos en pruebas.
- `camera` y la sesión ARCore no pueden usar la cámara a la vez: libera el controlador de `camera` antes de abrir la sesión AR y reábrelo al volver.
- ARCore requiere dispositivo compatible: detectar disponibilidad y ofrecer una alternativa (ficha sin AR) cuando no haya soporte.

## 11. Seguridad y datos

- Secretos y claves (APIs externas, firma del APK) fuera del repositorio: `google-services.json`, `key.properties` y keystores en `.gitignore`; claves de API restringidas por paquete/SHA-1.
- Reglas de seguridad de Firestore: denegar por defecto; el usuario solo lee/escribe sus propias `Visita`, `Favorito` y `Reconocimiento`; la edición del catálogo solo para el rol administrador, validado en servidor (reglas), no solo en la UI.
- Validar entradas (formularios de auth y administración) y datos recibidos de APIs externas.
- Minimizar datos personales; no registrar tokens, correos ni coordenadas exactas del usuario en logs.
- Fechas almacenadas en UTC.
- `firebase_options.dart` (generado por `flutterfire configure`) contiene la clave de API: no se usa en Android, donde la configuración viene de `google-services.json` (fuera del repositorio).

## 12. Calidad y pruebas

- `analysis_options.yaml` con `flutter_lints` (o `very_good_analysis`) y reglas estrictas; `dart format` obligatorio.
- Pruebas obligatorias:
  - **Unitarias**: UseCases, Repository Implementations (con DataSources simulados) y ViewModels.
  - **Widgets**: atoms/molecules/organisms clave y pages principales.
  - **Integración**: flujo mínimo del MVP.
- El dominio se prueba sin Flutter ni Firebase (Dart puro).
- Prohibido borrar, saltar o debilitar tests para obtener verde.

## 13. Comandos habituales

```bash
flutter pub get
dart format .
flutter analyze
flutter test
flutter test integration_test
flutter build apk --release        # APK firmado (requiere key.properties local)
```

Definición de terminado: `dart format`, `flutter analyze`, `flutter test` y la compilación en verde, y criterios de aceptación cumplidos. Informa qué ejecutaste y qué no.

## 14. Despliegue

- APK Android firmado, distribuido con Firebase App Distribution. Si el APK universal supera 80 MB, se distribuye un APK `arm64-v8a`.
- `applicationId`: `ec.edu.espe.smarttourismar` (no se cambia una vez registrado en Firebase).
- `User-Agent` de las peticiones HTTP: `SmartTourismAR/<versión> (+https://github.com/cmacuna7/smart_tourism_ar)`.
- La firma y las credenciales de distribución viven en secretos locales o de CI, nunca en el repositorio.

## 15. Convenciones de trabajo

- Respeta la arquitectura de este documento. No hagas refactors fuera del alcance de la tarea.
- Responde y documenta en español; los identificadores de código en inglés o español de forma consistente con las entidades ya definidas (`AtractivoTuristico`, `Visita`, etc.).
- Límites orientativos: función ≤ 30 líneas, ≤ 3 parámetros, ≤ 2 niveles de anidación.
- Nombres con intención, constantes con nombre, sin código muerto ni `print` (usa un logger).
- Commits pequeños y descriptivos (Git/GitHub); decisiones difíciles de revertir → ADR en `docs/adr/` (mapas, SQLite y reconocimiento ya están decididos en los ADR 0001 a 0003).
