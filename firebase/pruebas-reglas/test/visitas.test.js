// RF-08, TC-078, TC-109: visitas propias, idempotencia y validación de campos.
import { describe, it, before, after, beforeEach } from 'node:test';
import {
  doc, getDoc, setDoc, updateDoc, deleteDoc, getDocs, collection, collectionGroup,
  query, limit,
} from 'firebase/firestore';
import {
  crearEntorno, como, anonimo, sembrarBase, atractivoBase, visitaBase, enMinutos,
  assertFails, assertSucceeds, TURISTA, OTRO, ADMIN,
} from './entorno.js';

const ID = '5f0c7a2e-1b64-4c7e-9f5e-2a1d8a3b9c01';

describe('usuarios/{uid}/visitas/{id}', () => {
  let entorno;
  before(async () => { entorno = await crearEntorno(); });
  after(async () => { await entorno.cleanup(); });
  beforeEach(async () => {
    await entorno.clearFirestore();
    await sembrarBase(entorno);
  });

  const ref = (db, uid = TURISTA, id = ID) => doc(db, 'usuarios', uid, 'visitas', id);

  it('el propietario crea y lee su visita', async () => {
    const db = como(entorno, TURISTA);
    await assertSucceeds(setDoc(ref(db), visitaBase(TURISTA)));
    await assertSucceeds(getDoc(ref(db)));
  });

  it('acepta reconocimientoId opcional y origen reconocimiento', async () => {
    const db = como(entorno, TURISTA);
    await assertSucceeds(setDoc(ref(db), visitaBase(TURISTA, {
      origen: 'reconocimiento', reconocimientoId: 'r-1',
    })));
  });

  it('reintento idempotente: reescribir los mismos datos es aceptado', async () => {
    const db = como(entorno, TURISTA);
    const datos = visitaBase(TURISTA);
    await assertSucceeds(setDoc(ref(db), datos));
    await assertSucceeds(setDoc(ref(db), datos));
  });

  it('niega reescribir con datos distintos', async () => {
    const db = como(entorno, TURISTA);
    await assertSucceeds(setDoc(ref(db), visitaBase(TURISTA)));
    await assertFails(setDoc(ref(db), visitaBase(TURISTA, { origen: 'geolocalizacion' })));
    await assertFails(updateDoc(ref(db), { origen: 'geolocalizacion' }));
  });

  it('TC-078: niega crear o leer visitas de otro usuario', async () => {
    const intruso = como(entorno, OTRO);
    await assertFails(setDoc(ref(intruso, TURISTA), visitaBase(TURISTA)));
    await assertSucceeds(setDoc(ref(como(entorno, TURISTA)), visitaBase(TURISTA)));
    await assertFails(getDoc(ref(intruso, TURISTA)));
    await assertFails(deleteDoc(ref(intruso, TURISTA)));
  });

  it('niega suplantar el usuarioId del documento', async () => {
    const db = como(entorno, TURISTA);
    await assertFails(setDoc(ref(db), visitaBase(OTRO)));
  });

  it('niega sin autenticar', async () => {
    const db = anonimo(entorno);
    await assertFails(setDoc(ref(db), visitaBase(TURISTA)));
    await assertFails(getDoc(ref(db)));
  });

  it('niega campos extra, faltantes y tipos incorrectos', async () => {
    const db = como(entorno, TURISTA);
    await assertFails(setDoc(ref(db), visitaBase(TURISTA, { extra: 1 })));
    const { origen: _origen, ...sinOrigen } = visitaBase(TURISTA);
    await assertFails(setDoc(ref(db), sinOrigen));
    await assertFails(setDoc(ref(db), visitaBase(TURISTA, { origen: 'otro' })));
    await assertFails(setDoc(ref(db), visitaBase(TURISTA, { atractivoId: 5 })));
    await assertFails(setDoc(ref(db), visitaBase(TURISTA, { reconocimientoId: 5 })));
    await assertFails(setDoc(ref(db), visitaBase(TURISTA, { fechaUtc: '2026-01-01' })));
  });

  it('niega fecha futura (más de 5 min) y fecha absurda', async () => {
    const db = como(entorno, TURISTA);
    await assertFails(setDoc(ref(db), visitaBase(TURISTA, { fechaUtc: enMinutos(10) })));
    await assertSucceeds(setDoc(ref(db, TURISTA, 'ok-1'), visitaBase(TURISTA, { fechaUtc: enMinutos(2) })));
    await assertFails(setDoc(ref(db, TURISTA, 'ok-2'), visitaBase(TURISTA, {
      fechaUtc: enMinutos(-60 * 24 * 365 * 10),
    })));
  });

  it('niega visitas a un atractivo inexistente', async () => {
    const db = como(entorno, TURISTA);
    await assertFails(setDoc(ref(db), visitaBase(TURISTA, { atractivoId: 'no_existe' })));
  });

  it('niega ids de documento inválidos', async () => {
    const db = como(entorno, TURISTA);
    await assertFails(setDoc(ref(db, TURISTA, 'id con espacios!'), visitaBase(TURISTA)));
  });

  it('niega ids de documento de más de 64 caracteres', async () => {
    const db = como(entorno, TURISTA);
    await assertSucceeds(setDoc(ref(db, TURISTA, 'a'.repeat(64)), visitaBase(TURISTA)));
    await assertFails(setDoc(ref(db, TURISTA, 'a'.repeat(65)), visitaBase(TURISTA)));
  });

  it('B-1: niega un atractivoId que no es un slug antes de consultar exists()', async () => {
    const db = como(entorno, TURISTA);
    for (const malo of ['../usuarios/x', 'A', 'con espacio', 'ab', 'a'.repeat(61), '']) {
      await assertFails(setDoc(ref(db, TURISTA, 'v-malo'), visitaBase(TURISTA, { atractivoId: malo })));
    }
  });

  it('B-1: un atractivo existente con id no slug se niega solo por el formato', async () => {
    await entorno.withSecurityRulesDisabled(async (contexto) => {
      await setDoc(doc(contexto.firestore(), 'atractivos', 'Slug_Malo'), atractivoBase('x', 1));
    });
    const db = como(entorno, TURISTA);
    await assertFails(setDoc(ref(db, TURISTA, 'v-slug'), visitaBase(TURISTA, { atractivoId: 'Slug_Malo' })));
  });

  it('M-1: list solo con limit <= 50; sin límite o ajeno se deniega', async () => {
    const db = como(entorno, TURISTA);
    const coleccion = collection(db, 'usuarios', TURISTA, 'visitas');
    await assertSucceeds(getDocs(query(coleccion, limit(50))));
    await assertFails(getDocs(query(coleccion, limit(51))));
    await assertFails(getDocs(coleccion));
    const ajena = collection(como(entorno, OTRO), 'usuarios', TURISTA, 'visitas');
    await assertFails(getDocs(query(ajena, limit(10))));
  });

  it('B-1: collectionGroup de visitas denegado (propio, ajeno y administrador)', async () => {
    await assertSucceeds(setDoc(ref(como(entorno, TURISTA)), visitaBase(TURISTA)));
    for (const uid of [TURISTA, OTRO, ADMIN]) {
      await assertFails(getDocs(query(collectionGroup(como(entorno, uid), 'visitas'), limit(10))));
    }
  });

  it('el propietario puede borrar su visita', async () => {
    const db = como(entorno, TURISTA);
    await assertSucceeds(setDoc(ref(db), visitaBase(TURISTA)));
    await assertSucceeds(deleteDoc(ref(db)));
  });
});
