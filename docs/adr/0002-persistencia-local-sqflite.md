# ADR 0002: Persistencia local con `sqflite`

- **Estado:** Aceptada
- **Fecha:** 2026-11-26

## Contexto

El MVP exige soporte offline básico en SQLite: caché del catálogo de atractivos y datos locales de visitas y favoritos. El PDF permite `sqflite` o `Drift`. El equipo necesita avanzar rápido y el esquema local es pequeño (pocas tablas).

## Alternativas

1. **`sqflite`:** acceso SQL directo, sin generación de código, curva de aprendizaje mínima.
2. **`Drift`:** consultas tipadas y migraciones verificadas, pero requiere `build_runner` y generación de código, y añade complejidad de configuración.

## Decisión

Usar **`sqflite`** como única librería SQLite del proyecto. No se mezcla con `Drift`.

- El acceso vive solo en `data/datasources/local/`.
- Esquema versionado con `onCreate`/`onUpgrade` y migraciones compatibles hacia atrás.
- Restricciones también en la base local: `PRIMARY KEY`, `UNIQUE`, `FOREIGN KEY` (activando `PRAGMA foreign_keys = ON`) y `CHECK` cuando aplique.
- Consultas siempre parametrizadas (`?`); sin concatenar entradas en SQL.

## Consecuencias

- **Positivas:** arranque rápido, sin generación de código en el build, dependencia ligera, fácil de depurar con SQL directo.
- **Negativas / riesgos:** sin tipado en consultas (errores de columnas en tiempo de ejecución), mapeo manual en los Models, migraciones escritas a mano. Se mitiga con pruebas unitarias de los DataSources locales y de las migraciones, usando `sqflite_common_ffi` para ejecutarlas en el entorno de pruebas.
- **Reglas derivadas:** nombres de tablas y columnas como constantes; los Models de `data` convierten a/desde `Map<String, Object?>`; `domain` y `presentation` no conocen SQLite.
- **Reversibilidad:** alta si el acceso permanece aislado en los DataSources locales.
