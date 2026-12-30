# Smart Tourism AR - Guía de diseño de interfaz

Referencia visual aportada por el usuario: [`diseno/referencia-ui-1.png`](diseno/referencia-ui-1.png) (app de viajes con pantalla de detalle a la izquierda y pantalla de inicio a la derecha). Es una **referencia de estilo y de estructura**, no un diseño a copiar: la referencia tiene precios, reservas, reseñas y avatares sociales que esta app no tiene.

Las reglas de [CLAUDE.md](../CLAUDE.md) siguen mandando: Atomic Design, Material 3, sin colores ni tamaños sueltos en widgets (todo en el tema y en constantes con nombre), accesibilidad (RNF-12).

## 1. Lenguaje visual extraído de la referencia

| Elemento | Rasgo en la referencia | Cómo se adapta |
|---|---|---|
| Fondo | Crema cálido, no blanco puro | `surface` crema; tarjetas y hoja de detalle en blanco |
| Acento | Coral/rosa en el botón principal y el ítem activo de la barra | `primary` coral; solo para la acción principal de cada pantalla |
| Colores de apoyo | Lavanda (rejilla de categorías, etiqueta secundaria), menta (etiqueta destacada) | `secondaryContainer` lavanda y `tertiaryContainer` menta |
| Texto principal | Casi negro | `onSurface` |
| Titulares | Serif elegante, grande | Fuente serif solo para titulares (ver 4) |
| Cuerpo y etiquetas | Sans-serif limpia | Fuente por defecto de Material |
| Formas | Muy redondeadas: píldoras, tarjetas de 24-28 dp, botones circulares | `shape` M3 con radios grandes, definidos como constantes en el tema |
| Imagen | Foto a sangre en la parte superior, con botones circulares blancos encima | Cabecera de imagen con degradado oscuro para legibilidad |
| Hoja de contenido | Hoja blanca con esquinas superiores redondeadas que sube sobre la foto | `DraggableScrollableSheet` o columna con esquinas redondeadas |
| Barra inferior | Píldora flotante con el ítem activo en círculo coral | `NavigationBar` M3 personalizada |
| Barra de acción | Franja beige abajo con texto a la izquierda y botón píldora con flecha en círculo coral | Barra inferior de la ficha |

## 2. Paleta y tema

Valores orientativos, a afinar al implementarlos. El único color "suelto" permitido es la semilla; el resto sale de `ColorScheme.fromSeed` y de `ColorScheme.copyWith` en `lib/core/theme/`.

| Rol M3 | Valor orientativo | Uso |
|---|---|---|
| `primary` | coral `#E8566F` | Botón principal, ítem activo, corazón activo |
| `onPrimary` | ver nota de contraste | Texto e iconos sobre el coral |
| `surface` (fondo) | crema `#F6F0E9` | Fondo de pantallas |
| `surfaceContainerLowest` | blanco | Tarjetas y hoja de detalle |
| `secondaryContainer` | lavanda `#CFC9F7` | Rejilla de categorías, etiqueta secundaria |
| `tertiaryContainer` | menta `#B4E9E2` | Etiqueta destacada (distancia o "Visitado") |
| `onSurface` | casi negro `#1B1B1F` | Texto principal |

**Nota de contraste (RNF-12, texto >= 4.5:1):** el blanco sobre coral claro suele quedar por debajo de 4.5:1 (resuelto en la sección 2.1). Opciones: coral más oscuro para botones con texto, o texto oscuro sobre el coral, o texto solo en el costado del botón y el coral reservado al círculo con el icono. Hay que comprobarlo con la prueba `meetsGuideline(textContrastGuideline)`. Sobre fotos, el texto siempre va sobre un degradado.

`kColorSemilla` pasa de teal a coral y el tema claro se reajusta. El tema oscuro se mantiene y debe cumplir el mismo contraste.

### 2.1 Implementación del tema y contraste (primera entrega de UI)

Tokens en `lib/core/theme/tokens.dart`; tema en `lib/core/theme/tema_app.dart`.

| Token | Valor | Uso |
|---|---|---|
| `kColorSemilla` | `#E8566F` (coral) | Semilla de `ColorScheme.fromSeed` y del tema oscuro |
| `kColorCoralAccion` | `#C62F4B` | `primary` del tema claro (botones con texto blanco) |
| `kColorSobreCoral` | `#FFFFFF` | `onPrimary` |
| `kColorCrema` | `#F6F0E9` | `surface` (fondo de pantallas) |
| `kColorTarjeta` | `#FFFFFF` | `surfaceContainerLowest` (tarjetas, hojas) |
| `kColorLavanda` | `#CFC9F7` | `secondaryContainer` |
| `kColorMenta` | `#B4E9E2` | `tertiaryContainer` |
| `kColorTextoPrincipal` | `#1B1B1F` | `onSurface` y texto sobre lavanda y menta |

Decisión de contraste: el coral puro `#E8566F` con texto blanco da **3.50:1** (insuficiente para texto). Se usa un coral más oscuro para `primary`: `#C62F4B` con blanco da **5.37:1**, y sobre el fondo crema da 4.75:1 (también válido como texto de enlace). El texto casi negro sobre lavanda da 10.9:1, sobre menta 12.8:1 y sobre crema 15.2:1. La prueba `test/core/theme/contraste_test.dart` calcula la razón de contraste WCAG de los pares de texto (>= 4.5:1) y de componentes como bordes de campos y el color primario (>= 3:1), en el tema claro y en el oscuro, y comprueba que el coral puro **no** cumple (documenta por qué existe `kColorCoralAccion`). Las formas usan los radios de `Radios` (campos 20, tarjetas 28, hojas 32, píldora) y los botones son píldoras de 56 dp de alto.

## 3. Mapa de pantallas

### 3.1 Inicio / Catálogo (equivale a la pantalla derecha)

| Referencia | En Smart Tourism AR |
|---|---|
| "Good Morning / Hi, Alexandra" | "Hola, {nombre}" con el nombre del `Usuario` |
| Campana de notificaciones | **No se incluye** (notificaciones push están fuera de alcance) |
| Avatar | Acceso a Perfil (inicial del nombre; sin foto de perfil) |
| Barra de búsqueda con botón de filtro | Búsqueda por nombre (sin distinguir tildes ni ñ, ya implementada) y filtro por categoría |
| Rejilla de iconos (Hotels, Flights...) | Categorías de `CategoriaAtractivo`: Monumentos, Sitios históricos, Museos, Naturaleza, Otros. Solo se muestran las que tengan atractivos |
| "Popular picks / See all" | "Atractivos destacados / Ver todos": tarjetas horizontales con imagen, nombre y, si hay ubicación, distancia |
| Etiqueta con bandera | Etiqueta con la categoría o la ciudad |
| Estrellas y precio | **No existen** (sin reseñas ni precios). Se muestra distancia o categoría |
| Barra inferior (Home, brújula, calendario, perfil) | Inicio, Mapa, **Reconocer** (acción central destacada con la cámara), Mis visitas y favoritos, Perfil |

### 3.2 Ficha del atractivo (equivale a la pantalla izquierda)

| Referencia | En Smart Tourism AR |
|---|---|
| Imagen a sangre con atrás, compartir y corazón | Imagen del atractivo (asset), atrás y favorito. "Compartir" queda fuera del MVP |
| Miniaturas circulares sobre la hoja | Solo si el atractivo tiene más de una imagen (el MVP tiene una) |
| Ubicación con bandera ("London, UK") | "Quito, Ecuador" con icono de ubicación |
| Título grande serif | Nombre del atractivo |
| Etiqueta de precio y "7 days" | Distancia a pie y duración estimada, cuando hay ruta; si no, se omite |
| Estrellas y reseñas | Se omite |
| Chips (Hill, Beach...) | Categoría del atractivo |
| "Pick details" + texto | "Historia" (descripción histórica) y "Cultura" (descripción cultural) |
| "Just check-in" con avatares | "Marcar como visitado" (RF-08); se muestra "Visitado" si ya se registró |
| Botón "Book this Trip" | Botón principal **"Ver en AR"** (RF-04). Acciones secundarias: "Escuchar" (narración, RF-05) y "Cómo llegar" (ruta, RF-07) |

Si el dispositivo no admite ARCore, "Ver en AR" se sustituye por la ficha sin AR con un aviso (RF-04-E02).

### 3.3 Pantallas no cubiertas por la referencia (mismo lenguaje)
- **Inicio de sesión y registro:** imagen de un atractivo arriba y hoja blanca redondeada con el formulario, botón principal en píldora.
- **Reconocimiento (cámara):** vista a pantalla completa, controles circulares blancos, hoja inferior que sube al reconocer.
- **Mapa:** mapa a pantalla completa con tarjeta inferior del atractivo seleccionado y el indicador de rumbo.
- **Visitas y favoritos:** lista de tarjetas como "Atractivos destacados".
- **Estados vacíos, de carga y de error:** mismo estilo, con mensaje claro y una acción.

## 4. Tipografía

- Titulares y nombre del atractivo: fuente **serif** de licencia abierta (por ejemplo Fraunces o Instrument Serif, SIL OFL), **empaquetada como asset** en `assets/fonts/` y declarada en `pubspec.yaml`. No se usa `google_fonts`: descarga en ejecución y rompe el uso sin conexión.
- Cuerpo y etiquetas: la fuente sans por defecto de Material.
- **Fuente elegida: Instrument Serif** (SIL Open Font License 1.1), solo peso regular. Archivos en `assets/fonts/InstrumentSerif-Regular.ttf` y licencia en `assets/fonts/OFL.txt`, declarada en `pubspec.yaml` como familia `InstrumentSerif` (constante `kFuenteTitulares`). Origen: repositorio `google/fonts` (carpeta `ofl/instrumentserif`). Se aplica a `display*` y `headline*` del `TextTheme`, sin negrita sintética. Si el usuario prefiere el archivo definitivo de Fraunces u otra serif, basta sustituir el `.ttf` y el nombre de la familia.
- Texto escalable al 130 % sin recortes (RNF-12).

## 5. Componentes (Atomic Design)

Compartidos en `lib/core/ui/`; los específicos de una feature, en su feature.

| Nivel | Componentes |
|---|---|
| Atoms | Botón circular con icono sobre imagen, etiqueta (chip) píldora, icono de categoría circular, botón principal píldora con círculo y flecha, imagen con degradado, avatar con inicial |
| Molecules | Campo de búsqueda con botón de filtro, ítem de categoría (icono + texto), encabezado de saludo, fila de ubicación, grupo de chips, ítem de la barra inferior |
| Organisms | Rejilla de categorías, tarjeta de atractivo destacado, carrusel horizontal de tarjetas, barra inferior flotante, barra de acción de la ficha, cabecera de imagen con botones, formulario de acceso |
| Templates | Plantilla con cabecera de imagen y hoja redondeada, plantilla con barra inferior de navegación, plantilla de formulario |
| Pages | Inicio, Ficha, Inicio de sesión, Registro, Reconocimiento, Mapa, Mis visitas y favoritos, Perfil |

Átomos, moléculas, organismos y templates no usan Riverpod ni UseCases; solo las pages se conectan al ViewModel (CLAUDE.md sección 4).

## 6. Accesibilidad y rendimiento

- Áreas táctiles de al menos 48 dp, también en los botones circulares pequeños.
- `Semantics` con etiqueta en todos los controles de iconos (atrás, favorito, reconocer, escuchar, ver en AR).
- Texto sobre imagen solo con degradado; contraste >= 4.5:1.
- Imágenes de los atractivos desde assets con tamaño acotado (`cacheWidth`) para no superar los 400 MB de memoria (RNF-04).
- Navegación con GoRouter: la barra inferior como `StatefulShellRoute` o `ShellRoute` sin estado, según el plano (plan 6.3, decisión D-08). La pantalla de reconocimiento/AR es una ruta propia fuera de la barra (plan 4.4).

## 7. Qué no se hace

- Precios, reservas, reseñas con estrellas, avatares de otros usuarios, compartir y notificaciones: fuera del alcance del MVP.
- Banderas como imagen: se usa el icono de ubicación.
- Copiar las imágenes de la referencia (Londres): son solo muestra de estilo. Las imágenes reales son las fotos de los 5 atractivos de Quito.

## 8. Estructura de pantallas implementada (Fase de autenticación y navegación)

| Pieza | Ubicación |
|---|---|
| Átomos compartidos | `lib/core/ui/atoms/`: `BotonPrincipal` (se deshabilita y muestra progreso al cargar), `AvatarInicial`, `IconoMarca` |
| Moléculas compartidas | `lib/core/ui/molecules/`: `CampoTexto`, `CampoContrasena` (mostrar/ocultar), `AvisoError` (región viva), `EncabezadoSaludo`, `EstadoVacio`, `ItemBarra`, `EncabezadoMarca` |
| Organismos compartidos | `lib/core/ui/organisms/`: `BarraNavegacionFlotante` |
| Templates compartidos | `lib/core/ui/templates/`: `PlantillaHojaFormulario`, `PlantillaConBarra`, `PlantillaCentrada` |
| Auth (feature) | `lib/features/auth/presentation/`: molécula `CabeceraAcceso`; organismos `FormularioInicioSesion`, `FormularioRegistro`, `ContenidoPerfil`, `DialogoPendientes`; pages `InicioSesionPage`, `RegistroPage`, `PerfilPage`; ViewModels `InicioSesionViewModel`, `RegistroViewModel`, `CierreSesionViewModel` |
| Sesión | `sesion_dependencias.dart`: `sesionProvider` (ver abajo) |
| App | `lib/app/pages/`: `CargandoSesionPage`, `InicioPage` y su `PanelInicio` (tonto, recibe el saludo ya formado con `saludoUsuario`), `NavegacionPrincipalPage` (shell), `ProximamentePage` (con `tituloAppBar` opcional), `RutaNoEncontradaPage` (`errorBuilder`, sin mostrar URI ni excepción); `lib/app/router/`: `app_router.dart`, `redireccion_sesion.dart`, `rutas.dart` |

Rutas: `/cargando`, `/login`, `/registro` (fuera de la barra); `/` (Inicio), `/mapa`, `/visitas`, `/perfil` como ramas de un `StatefulShellRoute.indexedStack`; `/reconocer` como ruta propia fuera de la barra (botón central). Mapa, Visitas y Reconocer muestran "Próximamente" hasta sus fases.

### 8.1 Sesión y `redirect` (RF-01-E08, hallazgo H16)

`observarSesion()` no es un stream compartido: cada llamada abre una suscripción propia sobre Firebase Auth y la resolución del perfil (hoy ya la usa el disparador de sincronización). Para que la UI y el router no abran más suscripciones, `sesionProvider` (un `Notifier<EstadoSesion>`) se suscribe una sola vez y es la **fuente única de la sesión en presentación**. Estados: `SesionCargando`, `SinSesion`, `SesionIniciada(usuario)`.

- Un consumidor tardío recibe el usuario actual porque el estado inicial parte de `AuthRepository.usuarioActual` y porque Firebase Auth emite el estado vigente al suscribirse.
- Si el stream falla, se deniega por defecto (`SinSesion`).
- El router lee `sesionProvider` mediante un `ValueNotifier` que alimenta `refreshListenable` y el `redirect` (función pura `redirigirSegunSesion`, probada en sus 3 estados). Así un cambio de sesión no recrea el `GoRouter`.
- Redirecciones: cargando, todo a `/cargando`; sin sesión, todo salvo `/login` y `/registro` a `/login`; con sesión, `/login`, `/registro` y `/cargando` al inicio. Rutas desconocidas quedan protegidas por defecto.
- Limitación: al redirigir a `/login` se pierde la ruta original (no hay `from`); un enlace profundo recibido durante la carga entra por el inicio. Pendiente para cuando haya enlaces profundos.
- `sesionProvider` no tiene timeout en el estado "cargando": decisión deliberada, para no mandar al login a quien sí tiene sesión si la fuente tarda (Firebase Auth emite siempre al suscribirse).
- Si un login o registro tiene éxito pero `sesionProvider` no lo refleja (p. ej. su stream falló), el ViewModel lo recrea (`asegurarSesionVigente`), ya que su estado inicial parte de `AuthRepository.usuarioActual` (B-4).
- `ejecutarSeguro` (core/utils) convierte una `Exception` inesperada en `DesconocidoFailure` registrando solo el tipo; los `Error` de programación se propagan y no se disfrazan de fallo de dominio.

### 8.2 Accesibilidad aplicada

Áreas táctiles de al menos 48 dp (verificadas con `androidTapTargetGuideline`), etiquetas en controles de iconos, contraste verificado con `textContrastGuideline`, errores de formulario como región viva, titulares como encabezados, `autofillHints` (`username`/`password` en el login, `name`/`email`/`newPassword` en el registro), campos de solo lectura mientras se envía y sin sugerencias en contraseñas. Los nombres y correos no se registran en logs.

### 8.3 Seguridad en la UI

- Campos de contraseña (`CampoTexto.esSecreto`): sin sugerencias, autocorrección ni aprendizaje del teclado, tanto con el texto oculto como visible; teclado `text` mientras está oculta y `visiblePassword` solo al mostrarla. La contraseña visible vuelve a ocultarse al enviar el formulario (I-2); no se oculta al pasar a segundo plano (riesgo aceptado: el sistema ya oculta la vista previa de la app en la mayoría de dispositivos).
- `AutofillGroup` con `onDisposeAction: cancel`; el guardado de credenciales (`TextInput.finishAutofillContext()`) solo ocurre cuando la sesión pasa a iniciada (I-1).
- Cierre de sesión (B-2): si falla el conteo de operaciones pendientes, un diálogo pregunta "¿Cerrar de todos modos?" y solo entonces cierra descartando; cancelar, tocar fuera o el botón atrás equivalen a no cerrar.
- Rutas desconocidas (B-6): `RutaNoEncontradaPage` sin la URI ni la excepción; sin sesión, el `redirect` envía al login.

## 9. Catálogo, ficha y narración (Fase 3)

### 9.1 Decisiones

| Tema | Decisión |
|---|---|
| Inicio | La pestaña Inicio es el catálogo: `InicioPage` pone el saludo y el botón "Reconocer un atractivo" (`PanelInicio`, tonto) como encabezado de `CatalogoPage`, que añade el título, el buscador y la lista. Se retiró la tarjeta "Pronto podrás explorar". |
| Lista | Una columna de `TarjetaAtractivo` (imagen de 180 dp, etiqueta de categoría, nombre en serif y resumen de 2 líneas) en lugar de una rejilla: la referencia usa tarjetas anchas y con texto a 130 % una rejilla de dos columnas se recorta. Toda la tarjeta es un solo botón accesible (nombre, categoría y resumen) con la pista "Abre la ficha del atractivo". |
| Estados | Cargando (progreso con etiqueta), vacío sin conexión ("Conéctate para descargar el catálogo por primera vez" + Reintentar), vacío general, "Sin resultados" en búsquedas, error de lectura local con Reintentar y avisos informativos (`AvisoInformativo`, región viva): "Sin conexión: mostrando datos guardados" y "No se pudo actualizar, mostrando datos guardados". La lista nunca se oculta por un fallo del refresco. |
| Refresco | Al abrir: SQLite primero y refresco remoto después. Pull-to-refresh y "Reintentar" llaman al mismo `refrescar()`. Los inactivos no se listan (el dominio los excluye). |
| Búsqueda | Por nombre, sin tildes ni mayúsculas (`plegarTexto`), en cada pulsación (la lectura es local). Sin filtro por categoría ni por cercanía en esta fase (la ubicación y su permiso son de la Fase 6). |
| Ficha | `PlantillaCabeceraHoja`: imagen a sangre (42 % del alto) con degradado, botones circulares de atrás y favorito, hoja de esquinas redondeadas que sube 32 dp, y barra inferior fija con "Ver en AR". Contenido: nombre (encabezado), categoría, dirección y coordenadas, Historia, Cultura, Datos clave, Narración (controles y texto siempre visible). |
| Acciones futuras | "Ver en AR", "Cómo llegar", "Marcar como visitado" y el favorito aparecen **deshabilitados** con la pista "Disponible próximamente" y una nota visible. No navegan ni guardan nada (Fases 4 a 7). |
| Narración | `ControlesNarracion`: "Escuchar" → "Pausar" + "Detener" → "Reanudar" + "Detener". El estado ("Narrando", "Narración en pausa") y los avisos son regiones vivas. Sin `textoNarracion`, "Escuchar" queda deshabilitado con el mensaje visible. En API 24-25 "Pausar" detiene y avisa. Al salir de la ficha la voz se detiene. |
| No encontrado | Pantalla con icono, "Atractivo no encontrado", mensaje genérico (sin el id ni la excepción) y "Volver al catálogo". |
| Un solo motor de voz | `narradorVozProvider` es único: hay una narración activa a la vez y todas las `NarracionViewModel(id)` comparten su stream. Al desecharse una se detiene la voz aunque la hubiera iniciado otra. Es válido porque solo hay una ficha (más, en el futuro, la `ArPage` del mismo id) a la vez. |
| Imágenes | `ImagenConMarcador`: asset (prioridad, funciona sin red), luego URL https, luego marcador con icono. Decodificación acotada con `cacheWidth` (480 dp en tarjetas, 720 dp en la cabecera, por el factor de píxeles). La descripción accesible es "Foto de {nombre}". |

### 9.2 Componentes nuevos

`lib/core/ui/`: átomos `ImagenConMarcador`, `BotonCircular`, `EtiquetaPildora`; moléculas `CampoBusqueda`, `AvisoInformativo`, `FilaIconoTexto`, `ListaPuntos`; organismo `EstadoConAccion`; template `PlantillaCabeceraHoja`. En `lib/features/atractivos/presentation/`: organismos `TarjetaAtractivo`, `ControlesNarracion`, `ContenidoFicha`, `AccionesProximas`; pages `CatalogoPage`, `FichaPage`. Tokens nuevos en `tokens.dart` (alto de imagen, anchos de decodificación, fracción de cabecera, solape de la hoja).

### 9.3 Accesibilidad verificada

Pruebas con `androidTapTargetGuideline`, `labeledTapTargetGuideline` y `textContrastGuideline` en el catálogo (con datos, vacío y con aviso) y en la ficha (normal, narrando y no encontrada), más texto al 130 % sin desbordes. El botón circular mide 48 dp; los deshabilitados anuncian su motivo como sugerencia.
