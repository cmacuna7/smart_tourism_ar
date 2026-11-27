# ADR 0005: Plan Spark de Firebase, sin Firebase Storage

- **Estado:** Aceptada
- **Fecha:** 2026-11-27

## Contexto

El stack del enunciado incluye Firebase Storage para archivos. Desde el 3 de febrero de 2026, los proyectos en el plan Spark pierden el acceso de lectura y escritura a Cloud Storage for Firebase, y crear el bucket por defecto exige el plan Blaze ([FAQ oficial](https://firebase.google.com/docs/storage/faqs-storage-changes-announced-sept-2024)). Blaze requiere una cuenta de facturación con tarjeta. El equipo no dispone de tarjeta y el MVP solo necesita las imágenes de 5 atractivos.

## Alternativas

1. **Plan Blaze con alerta de presupuesto:** permite Storage con el nivel gratuito, pero exige tarjeta, y las alertas de presupuesto avisan sin cortar el gasto.
2. **Plan Spark sin Storage:** gratuito y sin tarjeta; las imágenes viajan como assets de la app o como URL públicas.
3. **Otro almacenamiento externo:** añade una integración y un servicio que el enunciado no pide.

## Decisión

Usar el plan **Spark** con **Firebase Authentication y Cloud Firestore únicamente**. **No se usa Firebase Storage ni Cloud Functions.**

- Las imágenes de los 5 atractivos van como **assets empaquetados** (`assets/imagenes/atractivos/`) y funcionan sin conexión. Alternativa: URL https públicas guardadas en Firestore (`imagenes[].url`).
- El modelo de datos usa `ImagenAtractivo { orden, rutaAsset?, url? }` (al menos uno de los dos); ver `docs/03-contratos-servicios.md`.
- Los modelos 3D de AR quedan fuera del MVP (panel 2D, P-10).
- La persistencia local de Firestore se desactiva; el modo offline lo resuelve SQLite (ADR 0002).
- RF-09 (Posterior) gestiona las URL y los textos del catálogo, no sube archivos.

## Consecuencias

- **Positivas:** sin costo ni tarjeta; menos superficie (sin `storage.rules` ni pruebas de Storage); las imágenes del MVP funcionan sin conexión.
- **Negativas / riesgos:**
  - El enunciado lista Firebase Storage como componente: esta decisión se aparta de él y hay que justificarla ante la evaluación (restricción de la plataforma desde 2026).
  - Cambiar una imagen empaquetada exige publicar una nueva versión de la app.
  - Las URL públicas no tienen control de acceso; solo se usan para contenido turístico público.
- **Reversibilidad:** media. Pasar a Blaze y Storage más adelante requiere un ADR nuevo, reglas de Storage y reintroducir `StorageRemoteDataSource`.
