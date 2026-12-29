// RF-03, RF-08, TC-078: reconocimientos propios con validación de rangos.
import { describe, it, before, after, beforeEach } from 'node:test';
import {
  doc, getDoc, setDoc, updateDoc, deleteDoc, getDocs, collection, collectionGroup,
  query, limit,
} from 'firebase/firestore';
import {
  crearEntorno, como, anonimo, sembrarBase, atractivoBase, reconocimientoBase, enMinutos,
  assertFails, assertSucceeds, TURISTA, OTRO, ADMIN,
} from './entorno.js';

const ID = '8d9e1c52-3f0a-4b8e-8f61-0c4b7a2d5e10';

describe('usuarios/{uid}/reconocimientos/{id}', () => {
  let entorno;
  before(async () => { entorno = await crearEntorno(); });
  after(async () => { await entorno.cleanup(); });
  beforeEach(async () => {
    await entorno.clearFirestore();
    await sembrarBase(entorno);
  });

  const ref = (db, uid = TURISTA, id = ID) =>
    doc(db, 'usuarios', uid, 'reconocimientos', id);

  it('el propietario crea y lee su reconocimiento (idempotente)', async () => {
    const db = como(entorno, TURISTA);
    const datos = reconocimientoBase(TURISTA);
    await assertSucceeds(setDoc(ref(db), datos));
    await assertSucceeds(setDoc(ref(db), datos));
    await assertSucceeds(getDoc(ref(db)));
  });

  it('TC-078: niega acceso a reconocimientos de otro usuario', async () => {
    const intruso = como(entorno, OTRO);
    await assertFails(setDoc(ref(intruso, TURISTA), reconocimientoBase(TURISTA)));
    await assertSucceeds(setDoc(ref(como(entorno, TURISTA)), reconocimientoBase(TURISTA)));
    await assertFails(getDoc(ref(intruso, TURISTA)));
    await assertFails(deleteDoc(ref(intruso, TURISTA)));
  });

  it('niega sin autenticar y suplantación', async () => {
    await assertFails(setDoc(ref(anonimo(entorno)), reconocimientoBase(TURISTA)));
    await assertFails(setDoc(ref(como(entorno, TURISTA)), reconocimientoBase(OTRO)));
  });

  it('niega reescribir con otros datos', async () => {
    const db = como(entorno, TURISTA);
    await assertSucceeds(setDoc(ref(db), reconocimientoBase(TURISTA)));
    await assertFails(updateDoc(ref(db), { confianza: 0.99 }));
  });

  it('niega rangos y tipos inválidos', async () => {
    const db = como(entorno, TURISTA);
    await assertFails(setDoc(ref(db), reconocimientoBase(TURISTA, { confianza: 1.5 })));
    await assertFails(setDoc(ref(db), reconocimientoBase(TURISTA, { confianza: -0.1 })));
    await assertFails(setDoc(ref(db), reconocimientoBase(TURISTA, { confianza: '0.9' })));
    await assertFails(setDoc(ref(db), reconocimientoBase(TURISTA, { umbralAplicado: 2 })));
    await assertFails(setDoc(ref(db), reconocimientoBase(TURISTA, { etiqueta: '' })));
    await assertFails(setDoc(ref(db), reconocimientoBase(TURISTA, { etiqueta: 'a'.repeat(65) })));
    await assertFails(setDoc(ref(db), reconocimientoBase(TURISTA, { versionModelo: 'v'.repeat(33) })));
  });

  it('niega campos extra, fecha futura y atractivo inexistente', async () => {
    const db = como(entorno, TURISTA);
    await assertFails(setDoc(ref(db), reconocimientoBase(TURISTA, { extra: 1 })));
    await assertFails(setDoc(ref(db), reconocimientoBase(TURISTA, { fechaUtc: enMinutos(20) })));
    await assertFails(setDoc(ref(db), reconocimientoBase(TURISTA, { atractivoId: 'no_existe' })));
  });

  it('niega cada campo obligatorio faltante', async () => {
    const db = como(entorno, TURISTA);
    for (const campo of [
      'usuarioId', 'atractivoId', 'etiqueta', 'confianza', 'umbralAplicado',
      'versionModelo', 'fechaUtc',
    ]) {
      const { [campo]: _quitado, ...incompleto } = reconocimientoBase(TURISTA);
      await assertFails(setDoc(ref(db, TURISTA, `falta-${campo}`), incompleto));
    }
  });

  it('niega ids de más de 64 caracteres y un atractivoId que no es slug', async () => {
    const db = como(entorno, TURISTA);
    await assertSucceeds(setDoc(ref(db, TURISTA, 'a'.repeat(64)), reconocimientoBase(TURISTA)));
    await assertFails(setDoc(ref(db, TURISTA, 'a'.repeat(65)), reconocimientoBase(TURISTA)));
    for (const malo of ['../usuarios/x', 'A', 'con espacio', 'ab', 'a'.repeat(61)]) {
      await assertFails(setDoc(ref(db, TURISTA, 'r-malo'), reconocimientoBase(TURISTA, {
        atractivoId: malo,
      })));
    }
  });

  it('B-1: un atractivo existente con id no slug se niega solo por el formato', async () => {
    await entorno.withSecurityRulesDisabled(async (contexto) => {
      await setDoc(doc(contexto.firestore(), 'atractivos', 'Slug_Malo'), atractivoBase('x', 1));
    });
    const db = como(entorno, TURISTA);
    await assertFails(setDoc(ref(db, TURISTA, 'r-slug'), reconocimientoBase(TURISTA, { atractivoId: 'Slug_Malo' })));
  });

  it('M-1: list solo con limit <= 50; sin límite o ajeno se deniega', async () => {
    const db = como(entorno, TURISTA);
    const coleccion = collection(db, 'usuarios', TURISTA, 'reconocimientos');
    await assertSucceeds(getDocs(query(coleccion, limit(50))));
    await assertFails(getDocs(query(coleccion, limit(51))));
    await assertFails(getDocs(coleccion));
    const ajena = collection(como(entorno, OTRO), 'usuarios', TURISTA, 'reconocimientos');
    await assertFails(getDocs(query(ajena, limit(10))));
  });

  it('B-1: collectionGroup de reconocimientos denegado', async () => {
    await assertSucceeds(setDoc(ref(como(entorno, TURISTA)), reconocimientoBase(TURISTA)));
    for (const uid of [TURISTA, OTRO, ADMIN]) {
      await assertFails(getDocs(query(collectionGroup(como(entorno, uid), 'reconocimientos'), limit(10))));
    }
  });
});
