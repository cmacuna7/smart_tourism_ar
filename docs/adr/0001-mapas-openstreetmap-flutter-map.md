# ADR 0001: Mapas con OpenStreetMap (`flutter_map` + OSRM)

- **Estado:** Aceptada
- **Fecha:** 2026-11-26

## Contexto

La app debe mostrar la geolocalización de los atractivos y generar rutas hacia los lugares identificados (funcionalidades 6 y 7 del enunciado). El PDF permite Google Maps u OpenStreetMap. El proyecto es académico, sin presupuesto, y necesita que el mapa siga siendo útil con conectividad limitada (soporte offline básico del MVP).

## Alternativas

1. **Google Maps (`google_maps_flutter` + Directions API):** integración madura, pero exige cuenta de facturación, clave de API restringida y tiene costos por uso. La caché de teselas offline está restringida por sus términos.
2. **OpenStreetMap con `flutter_map` + OSRM (o API gratuita equivalente):** sin facturación, datos abiertos, teselas cacheables y motor de rutas abierto.
3. **Mapbox:** buen soporte offline, pero requiere cuenta y tiene cuotas de pago.

## Decisión

Usar **OpenStreetMap** como proveedor de mapas:

- Renderizado con `flutter_map`.
- Rutas con **OSRM** (o una API gratuita compatible), consumida con Dio desde `data`, detrás del contrato de repositorio `RutaRepository` (ver `docs/03-contratos-servicios.md`).
- Caché de teselas en disco para las zonas de los atractivos del MVP.

## Consecuencias

- **Positivas:** sin costos ni tarjeta de facturación; sin clave de API de mapas que proteger; caché offline viable; el motor de rutas se puede reemplazar sin tocar `domain`.
- **Negativas / riesgos:**
  - El servidor público de teselas de OSM y el demo público de OSRM tienen políticas de uso aceptable (sin descargas masivas, `User-Agent` identificable, sin garantías de disponibilidad). Para uso real conviene un proveedor de teselas o una instancia propia de OSRM.
  - Las rutas requieren conexión; offline se degrada con un mensaje claro (ver sección 9 de `CLAUDE.md`).
  - La UX de mapa es menos pulida que la de Google Maps.
- **Reglas derivadas:** `flutter_map` y la API de rutas solo se usan en `data` y en adaptadores de `presentation`; `domain` expone coordenadas y `Ruta` como tipos propios. Timeouts explícitos en las llamadas de rutas.
- **Reversibilidad:** media; el contrato de repositorio aísla el cambio de proveedor.

## Enmienda (2026-11-26): alcance de la caché offline

Al revisar la [política oficial de teselas de OSM](https://operations.osmfoundation.org/policies/tiles/) se verificó que el servidor público **prohíbe la descarga masiva y la precarga de zonas para uso offline**. También exige un `User-Agent` que identifique la app, respetar la caché HTTP (mínimo 7 días) y limitar las conexiones de descarga a 2.

Consecuencias para esta decisión (la elección de OpenStreetMap se mantiene):
- La caché de teselas guarda **solo las teselas que el usuario ya visualizó**; no se precargan regiones.
- El mapa offline es de mejor esfuerzo: el requisito offline del MVP se cumple con el catálogo en SQLite (ADR 0002), no con el mapa.
- Si más adelante se necesita un mapa offline garantizado, hay que usar un proveedor que permita precarga o teselas autoalojadas, en un nuevo ADR.
- **Enmienda 2 (2026-11-27):** la caché de teselas usa la **caché integrada de `flutter_map` 8.2 o superior**, sin librería adicional. `flutter_map_tile_caching` queda descartada (licencia GPL-v3 y orientación a descarga masiva). Si el spike S3 falla, el plan B es `flutter_map_cache`, con un nuevo ADR. Ver `docs/plans/plan-arquitectura.md`.
- El demo público de OSRM lo opera FOSSGIS, sin garantías y con acceso revocable ([política de uso](https://github.com/Project-OSRM/osrm-backend/wiki/API%20Usage%20Policy)); sirve para desarrollo y demostración, no para producción.
