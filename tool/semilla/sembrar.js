#!/usr/bin/env node
// Siembra el catalogo de atractivos (tool/semilla/atractivos.json) en Firestore
// con el Admin SDK. El JSON se genera desde la semilla de la app
// (`dart run tool/semilla/generar_json.dart`); un test impide que diverjan.
//
// Uso (desde tool/semilla):
//   node sembrar.js                         simulacion (dry-run): no escribe ni conecta
//   node sembrar.js --confirmar             escribe; omite los que ya existen
//   node sembrar.js --confirmar --actualizar  reescribe los existentes con version + 1
//   --dry-run                               gana siempre sobre --confirmar
//   --proyecto <id>                         unica fuente del proyecto (obligatorio contra uno real;
//                                           GCLOUD_PROJECT solo se usa con el emulador)
//
// Destino:
//   - Emulador: FIRESTORE_EMULATOR_HOST=127.0.0.1:8080 (proyecto demo-*, sin credenciales).
//   - Proyecto real: GOOGLE_APPLICATION_CREDENTIALS apuntando a una clave de
//     servicio guardada FUERA del repositorio. El script nunca lee ni imprime esa clave.
import { readFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';
import { initializeApp, applicationDefault, deleteApp } from 'firebase-admin/app';
import { getFirestore, FieldValue } from 'firebase-admin/firestore';

export const RUTA_JSON = new URL('./atractivos.json', import.meta.url);
export const ACTUALIZADO_POR = 'semilla';

const PATRON_ID = /^[a-z0-9_]{3,60}$/;
const CATEGORIAS = ['monumento', 'sitio_historico', 'museo', 'naturaleza', 'otro'];

export function cargarAtractivos(ruta = RUTA_JSON) {
  const lista = JSON.parse(readFileSync(ruta, 'utf8'));
  if (!Array.isArray(lista) || lista.length === 0) {
    throw new Error('atractivos.json debe ser una lista no vacia');
  }
  lista.forEach(validar);
  return lista;
}

const CAMPOS = [
  'id', 'nombre', 'descripcionHistorica', 'descripcionCultural', 'categoria', 'latitud',
  'longitud', 'direccion', 'imagenes', 'contenidoAr', 'textoNarracion', 'etiquetaModelo',
  'idioma', 'activo',
];
const CAMPOS_IMAGEN = ['orden', 'rutaAsset', 'url'];
const CAMPOS_AR = ['titulo', 'datosClave', 'modelo3dUrl'];

/**
 * Validacion previa a escribir. El Admin SDK OMITE las reglas de seguridad de
 * Firestore, asi que esta funcion es la unica barrera de este script: replica
 * los limites de firebase/firestore.rules (campos, tamanos, https) y rechaza
 * campos desconocidos. `firebase/pruebas-reglas/test/semilla.test.js` comprueba
 * ademas que el JSON cumple las reglas reales escribiendo como administrador.
 */
export function validar(a) {
  const errores = [];
  const campo = (condicion, nombre) => { if (!condicion) errores.push(nombre); };
  campo(a !== null && typeof a === 'object' && !Array.isArray(a), 'atractivo');
  if (errores.length === 0) {
    campo(Object.keys(a).every((k) => CAMPOS.includes(k)), 'campos desconocidos');
    campo(PATRON_ID.test(a.id ?? ''), 'id');
    campo(texto(a.nombre, 120), 'nombre');
    campo(texto(a.descripcionHistorica, 5000), 'descripcionHistorica');
    campo(esTexto(a.descripcionCultural, 5000), 'descripcionCultural');
    campo(CATEGORIAS.includes(a.categoria), 'categoria');
    campo(rango(a.latitud, 90), 'latitud');
    campo(rango(a.longitud, 180), 'longitud');
    campo(esTexto(a.textoNarracion, 5000), 'textoNarracion');
    campo(a.idioma === 'es', 'idioma');
    campo(typeof a.activo === 'boolean', 'activo');
    campo(opcional(a.direccion, (v) => esTexto(v, 200)), 'direccion');
    campo(opcional(a.etiquetaModelo, (v) => esTexto(v, 64)), 'etiquetaModelo');
    campo(opcional(a.imagenes, imagenesValidas), 'imagenes');
    campo(opcional(a.contenidoAr, contenidoArValido), 'contenidoAr');
  }
  if (errores.length > 0) {
    throw new Error(`Atractivo invalido (${a?.id}): ${errores.join(', ')}`);
  }
}

const esTexto = (v, max) => typeof v === 'string' && v.length <= max;
const texto = (v, max) => esTexto(v, max) && v.length > 0;
const rango = (v, max) => typeof v === 'number' && Math.abs(v) <= max;
const opcional = (v, validador) => v === undefined || validador(v);
// Las reglas usan RE2, donde `.` no coincide con saltos de linea: los datos
// clave, las url y las rutas de asset con saltos de linea se rechazan aqui para
// que el script (que omite las reglas) no escriba lo que las reglas denegarian.
const sinSaltos = (v) => !/[\r\n]/.test(v);
const urlHttps = (v) => typeof v === 'string' && v.length <= 500 && /^https:\/\/.+/.test(v) && sinSaltos(v);
const soloCampos = (obj, permitidos) =>
  obj !== null && typeof obj === 'object' && !Array.isArray(obj)
  && Object.keys(obj).every((k) => permitidos.includes(k));

function imagenesValidas(lista) {
  return Array.isArray(lista) && lista.length <= 10 && lista.every((i) => (
    soloCampos(i, CAMPOS_IMAGEN)
    && Number.isInteger(i.orden) && i.orden >= 0
    && (i.rutaAsset !== undefined || i.url !== undefined)
    && opcional(i.rutaAsset, (v) => texto(v, 200) && sinSaltos(v))
    // La url debe ser https aunque haya rutaAsset (no se ignora por tener asset).
    && opcional(i.url, urlHttps)
  ));
}

function contenidoArValido(c) {
  return soloCampos(c, CAMPOS_AR)
    && texto(c.titulo, 120)
    && Array.isArray(c.datosClave) && c.datosClave.length <= 5
    && c.datosClave.every((d) => esTexto(d, 140) && sinSaltos(d))
    && opcional(c.modelo3dUrl, urlHttps);
}

/** Documento de Firestore: el id va aparte y los campos del servidor se anaden aqui. */
export function aDocumento({ id: _id, ...campos }, version) {
  return {
    ...campos,
    version,
    fechaActualizacionUtc: FieldValue.serverTimestamp(),
    actualizadoPor: ACTUALIZADO_POR,
  };
}

/**
 * Escribe los atractivos. Sin `actualizar`, un documento existente se omite
 * (no pisa ediciones de un administrador). Con `actualizar`, se reescribe con
 * version + 1. Cada documento va en su transaccion (idempotente y concurrente).
 */
export async function sembrar(db, atractivos, { actualizar = false } = {}) {
  const resumen = { creados: 0, actualizados: 0, omitidos: 0 };
  for (const atractivo of atractivos) {
    const ref = db.collection('atractivos').doc(atractivo.id);
    const efecto = await db.runTransaction(async (tx) => {
      const actual = await tx.get(ref);
      if (!actual.exists) {
        tx.set(ref, aDocumento(atractivo, 1));
        return 'creados';
      }
      if (!actualizar) return 'omitidos';
      const version = actual.data().version;
      if (!Number.isInteger(version) || version < 1) {
        throw new Error(`El documento ${atractivo.id} no tiene una version valida (${version}); no se actualiza`);
      }
      tx.set(ref, aDocumento(atractivo, version + 1));
      return 'actualizados';
    });
    resumen[efecto] += 1;
  }
  return resumen;
}

export function leerArgumentos(argv) {
  const opciones = { confirmar: false, actualizar: false, dryRun: false, proyecto: undefined };
  for (let i = 0; i < argv.length; i += 1) {
    const arg = argv[i];
    if (arg === '--confirmar') opciones.confirmar = true;
    else if (arg === '--actualizar') opciones.actualizar = true;
    else if (arg === '--dry-run') opciones.dryRun = true;
    else if (arg === '--proyecto') opciones.proyecto = argv[++i];
    else throw new Error(`Argumento desconocido: ${arg}`);
  }
  // --dry-run gana siempre sobre --confirmar, sin importar el orden.
  if (opciones.dryRun) opciones.confirmar = false;
  return opciones;
}

/** Texto del destino sin credenciales ni rutas de claves. */
export function describirDestino(entorno, proyecto) {
  const emulador = entorno.FIRESTORE_EMULATOR_HOST;
  if (emulador) return `emulador de Firestore en ${emulador} (proyecto ${proyecto ?? 'demo'})`;
  return `PROYECTO REAL ${proyecto}`;
}

export function comprobarDestino(entorno, proyecto) {
  if (entorno.FIRESTORE_EMULATOR_HOST) return;
  if (!proyecto) throw new Error('Contra un proyecto real indica --proyecto <id>');
  if (!entorno.GOOGLE_APPLICATION_CREDENTIALS) {
    throw new Error('Define GOOGLE_APPLICATION_CREDENTIALS (clave de servicio fuera del repo)');
  }
}

/**
 * El proyecto sale SOLO de --proyecto. GCLOUD_PROJECT se acepta unicamente con
 * el emulador (FIRESTORE_EMULATOR_HOST): una variable de entorno olvidada no
 * debe apuntar el script a un proyecto real.
 */
export function proyectoDestino(opciones, entorno) {
  if (opciones.proyecto) return opciones.proyecto;
  return entorno.FIRESTORE_EMULATOR_HOST ? entorno.GCLOUD_PROJECT : undefined;
}

export async function principal(argv, entorno = process.env, salida = console.log) {
  const opciones = leerArgumentos(argv);
  const atractivos = cargarAtractivos();
  const proyecto = proyectoDestino(opciones, entorno);
  salida(`Destino: ${describirDestino(entorno, proyecto)}`);
  if (!opciones.confirmar) {
    salida(`DRY-RUN: se sembrarian ${atractivos.length} atractivos (${atractivos.map((a) => a.id).join(', ')}).`);
    salida('No se escribio nada. Usa --confirmar para escribir.');
    return { creados: 0, actualizados: 0, omitidos: 0 };
  }
  comprobarDestino(entorno, proyecto);
  const emulador = Boolean(entorno.FIRESTORE_EMULATOR_HOST);
  const app = initializeApp(emulador ? { projectId: proyecto ?? 'demo-smart-tourism' } : { projectId: proyecto, credential: applicationDefault() });
  try {
    const resumen = await sembrar(getFirestore(app), atractivos, { actualizar: opciones.actualizar });
    salida(`Sembrado: ${resumen.creados} creados, ${resumen.actualizados} actualizados, ${resumen.omitidos} omitidos.`);
    return resumen;
  } finally {
    await deleteApp(app);
  }
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  principal(process.argv.slice(2)).catch((error) => {
    console.error(`Error: ${error.message}`);
    process.exitCode = 1;
  });
}
