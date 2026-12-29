// Utilidades compartidas por las pruebas de reglas (RNF-09).
// Requiere el emulador de Firestore: `firebase emulators:exec` define
// FIRESTORE_EMULATOR_HOST y @firebase/rules-unit-testing lo descubre solo.
import { readFileSync } from 'node:fs';
import {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} from '@firebase/rules-unit-testing';
import { doc, setDoc, serverTimestamp, Timestamp } from 'firebase/firestore';

export { assertFails, assertSucceeds };

export const PROYECTO = 'demo-smart-tourism';
export const ADMIN = 'admin1';
export const TURISTA = 'turista1';
export const OTRO = 'turista2';
export const ATRACTIVO = 'basilica_voto_nacional';

export async function crearEntorno() {
  const reglas = readFileSync(
    new URL('../../firestore.rules', import.meta.url),
    'utf8',
  );
  return initializeTestEnvironment({
    projectId: PROYECTO,
    firestore: { rules: reglas },
  });
}

/** Contexto autenticado con el correo `<uid>@example.com`. */
export function como(entorno, uid, claims = {}) {
  return entorno
    .authenticatedContext(uid, { email: `${uid}@example.com`, ...claims })
    .firestore();
}

export function anonimo(entorno) {
  return entorno.unauthenticatedContext().firestore();
}

/** Datos mínimos: dos turistas, un administrador y (opcional) un atractivo. */
export async function sembrarBase(entorno, { conAtractivo = true } = {}) {
  await entorno.withSecurityRulesDisabled(async (contexto) => {
    const db = contexto.firestore();
    const base = { nombre: 'Prueba', fechaCreacionUtc: Timestamp.now() };
    await setDoc(doc(db, 'usuarios', ADMIN), {
      ...base,
      correo: `${ADMIN}@example.com`,
      rol: 'administrador',
    });
    await setDoc(doc(db, 'usuarios', TURISTA), {
      ...base,
      correo: `${TURISTA}@example.com`,
      rol: 'turista',
    });
    await setDoc(doc(db, 'usuarios', OTRO), {
      ...base,
      correo: `${OTRO}@example.com`,
      rol: 'turista',
    });
    if (conAtractivo) {
      await setDoc(doc(db, 'atractivos', ATRACTIVO), atractivoBase('x', 1));
    }
  });
}

/** Documento de catálogo válido (la fecha la pone el servidor). */
export function atractivoBase(actualizadoPor, version = 1, extra = {}) {
  return {
    nombre: 'Basílica del Voto Nacional',
    descripcionHistorica: 'Templo neogótico del Centro Histórico de Quito.',
    descripcionCultural: 'Referente religioso y cultural.',
    categoria: 'sitio_historico',
    latitud: -0.215,
    longitud: -78.5075,
    textoNarracion: 'Texto de narración.',
    idioma: 'es',
    activo: true,
    version,
    fechaActualizacionUtc: serverTimestamp(),
    actualizadoPor,
    ...extra,
  };
}

export function visitaBase(uid, extra = {}) {
  return {
    usuarioId: uid,
    atractivoId: ATRACTIVO,
    fechaUtc: Timestamp.now(),
    origen: 'manual',
    ...extra,
  };
}

export function favoritoBase(uid, extra = {}) {
  return {
    usuarioId: uid,
    atractivoId: ATRACTIVO,
    fechaUtc: Timestamp.now(),
    ...extra,
  };
}

export function reconocimientoBase(uid, extra = {}) {
  return {
    usuarioId: uid,
    atractivoId: ATRACTIVO,
    etiqueta: ATRACTIVO,
    confianza: 0.93,
    umbralAplicado: 0.8,
    versionModelo: '1.0.0',
    fechaUtc: Timestamp.now(),
    ...extra,
  };
}

/** Marca de tiempo `minutos` en el futuro (positivo) o pasado (negativo). */
export function enMinutos(minutos) {
  return Timestamp.fromMillis(Date.now() + minutos * 60_000);
}
