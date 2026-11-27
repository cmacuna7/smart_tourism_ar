# ADR 0003: Reconocimiento de atractivos con TensorFlow Lite local

- **Estado:** Aceptada
- **Fecha:** 2026-11-26

## Contexto

El componente innovador del proyecto es el reconocimiento visual de atractivos turísticos con la cámara. El alcance mínimo es reconocer de 3 a 5 atractivos reales preseleccionados, y el MVP debe funcionar con soporte offline. El PDF admite un modelo preentrenado o un servicio de reconocimiento de imágenes.

## Alternativas

1. **Servicio en la nube de visión (Cloud Vision, etc.):** sin entrenamiento, pero requiere conexión, tiene latencia y costos por uso, y envía imágenes del usuario a un tercero.
2. **Modelo de clasificación local con TensorFlow Lite (`tflite_flutter`), entrenado con Teachable Machine y embebido en la app:** inferencia offline e inmediata, sin costo por consulta, imágenes que no salen del dispositivo.
3. **Modelo propio en servidor con API:** máxima flexibilidad, pero implica infraestructura y conexión permanente.

## Decisión

Usar un **modelo preentrenado local con TensorFlow Lite**, creado con Teachable Machine (clasificación de imágenes) y ejecutado con **`tflite_flutter`**, embebido como asset de la app.

- Una clase por atractivo (3 a 5) más una clase **"ninguno / fondo"** para evitar falsos positivos.
- Umbral mínimo de confianza configurable; por debajo se informa "no reconocido".
- Las etiquetas del modelo se asocian a `AtractivoTuristico` mediante un identificador estable.
- La inferencia se ejecuta detrás del contrato `ReconocimientoRepository` / `ReconocedorImagenes`; la implementación con `tflite_flutter` vive en `data`. `domain` no conoce TFLite.
- La inferencia no bloquea el hilo de UI (isolate o ejecución fuera del hilo principal).

## Consecuencias

- **Positivas:** funciona sin red, respuesta instantánea, sin costo por reconocimiento, mayor privacidad, cumple el soporte offline del MVP.
- **Negativas / riesgos:**
  - El modelo solo reconoce las clases entrenadas; añadir un atractivo exige reentrenar y publicar una nueva versión de la app.
  - La precisión depende de la calidad y variedad del dataset (iluminación, ángulos, horas del día). Hay que documentar el dataset y las métricas de validación en `docs/`.
  - Aumenta el tamaño del APK (unos pocos MB).
  - Los atractivos del MVP deben estar fijados antes de entrenar (ver sección 8 de `CLAUDE.md`).
- **Reglas derivadas:** el modelo y sus etiquetas se versionan como assets; se registra la versión del modelo en cada `Reconocimiento`; las pruebas de dominio usan un reconocedor simulado, no el modelo real.
- **Reversibilidad:** media; el contrato permite sustituir el motor (p. ej. un servicio remoto como respaldo) sin cambiar `domain` ni `presentation`.
