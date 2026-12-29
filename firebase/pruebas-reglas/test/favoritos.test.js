// RF-08, TC-078: favoritos propios. El id del documento es el atractivoId.
import { describe, it, before, after, beforeEach } from 'node:test';
import {
  doc, getDoc, setDoc, updateDoc, deleteDoc, getDocs, collection, collectionGroup,
  query, limit,
} from 'firebase/firestore';
import {
  crearEntorno, como, anonimo, sembrarBase, favoritoBase, enMinutos,
  assertFails, assertSucceeds, TURISTA, OTRO, ADMIN, ATRACTIVO,
} from './entorno.js';

describe('usuarios/{uid}/favoritos/{atractivoId}', () => {
  let entorno;
  before(async () => { entorno = await crearEntorno(); });
  after(async () => { await entorno.cleanup(); });
  beforeEach(async () => {
    await entorno.clearFirestore();
    await sembrarBase(entorno);
  });

  const ref = (db, uid = TURISTA, id = ATRACTIVO) =>
    doc(db, 'usuarios', uid, 'favoritos', id);

  it('el propietario crea, lee y borra su favorito', async () => {
    const db = como(entorno, TURISTA);
    await assertSucceeds(setDoc(ref(db), favoritoBase(TURISTA)));
    await assertSucceeds(getDoc(ref(db)));
    await assertSucceeds(deleteDoc(ref(db)));
  });

  it('borrar un favorito inexistente es inocuo', async () => {
    await assertSucceeds(deleteDoc(ref(como(entorno, TURISTA))));
  });

  it('reintento idempotente con los mismos datos', async () => {
    const db = como(entorno, TURISTA);
    const datos = favoritoBase(TURISTA);
    await assertSucceeds(setDoc(ref(db), datos));
    await assertSucceeds(setDoc(ref(db), datos));
  });

  // H1: un alta más nueva reemplaza a la anterior (última escritura); la
  // transacción del cliente decide, las reglas solo admiten fechas crecientes.
  it('H1: acepta reemplazar el favorito por uno con fecha posterior', async () => {
    const db = como(entorno, TURISTA);
    await assertSucceeds(setDoc(ref(db), favoritoBase(TURISTA, { fechaUtc: enMinutos(-10) })));
    await assertSucceeds(setDoc(ref(db), favoritoBase(TURISTA, { fechaUtc: enMinutos(-5) })));
    await assertSucceeds(updateDoc(ref(db), { fechaUtc: enMinutos(1) }));
  });

  it('H1: niega reemplazar por una fecha anterior', async () => {
    const db = como(entorno, TURISTA);
    await assertSucceeds(setDoc(ref(db), favoritoBase(TURISTA, { fechaUtc: enMinutos(-5) })));
    await assertFails(setDoc(ref(db), favoritoBase(TURISTA, { fechaUtc: enMinutos(-10) })));
    await assertFails(updateDoc(ref(db), { fechaUtc: enMinutos(-10) }));
  });

  it('H1: la misma fecha solo se acepta como reintento idéntico', async () => {
    const db = como(entorno, TURISTA);
    const datos = favoritoBase(TURISTA, { fechaUtc: enMinutos(-5) });
    await assertSucceeds(setDoc(ref(db), datos));
    await assertSucceeds(setDoc(ref(db), datos));
    await assertFails(setDoc(ref(db), { ...datos, extra: 1 }));
  });

  it('H1: niega reemplazar por una fecha futura (más de 5 min)', async () => {
    const db = como(entorno, TURISTA);
    await assertSucceeds(setDoc(ref(db), favoritoBase(TURISTA, { fechaUtc: enMinutos(-5) })));
    await assertFails(setDoc(ref(db), favoritoBase(TURISTA, { fechaUtc: enMinutos(30) })));
    await assertFails(updateDoc(ref(db), { fechaUtc: enMinutos(30) }));
  });

  it('H1: el reemplazo posterior conserva las demás validaciones', async () => {
    const db = como(entorno, TURISTA);
    await assertSucceeds(setDoc(ref(db), favoritoBase(TURISTA, { fechaUtc: enMinutos(-5) })));
    await assertFails(setDoc(ref(db), favoritoBase(TURISTA, { fechaUtc: enMinutos(1), extra: 1 })));
    await assertFails(setDoc(ref(db), favoritoBase(OTRO, { fechaUtc: enMinutos(1) })));
    await assertFails(setDoc(ref(db), favoritoBase(TURISTA, { fechaUtc: 'hoy' })));
    await assertFails(updateDoc(ref(db), { usuarioId: OTRO, fechaUtc: enMinutos(1) }));
  });

  it('M-1: list solo con limit <= 50; sin límite o ajeno se deniega', async () => {
    const db = como(entorno, TURISTA);
    const coleccion = collection(db, 'usuarios', TURISTA, 'favoritos');
    await assertSucceeds(getDocs(query(coleccion, limit(50))));
    await assertFails(getDocs(query(coleccion, limit(51))));
    await assertFails(getDocs(coleccion));
    const ajena = collection(como(entorno, OTRO), 'usuarios', TURISTA, 'favoritos');
    await assertFails(getDocs(query(ajena, limit(10))));
  });

  it('B-1: collectionGroup de favoritos denegado', async () => {
    await assertSucceeds(setDoc(ref(como(entorno, TURISTA)), favoritoBase(TURISTA)));
    for (const uid of [TURISTA, OTRO, ADMIN]) {
      await assertFails(getDocs(query(collectionGroup(como(entorno, uid), 'favoritos'), limit(10))));
    }
  });

  it('B-1: niega un id de favorito que no es slug', async () => {
    const db = como(entorno, TURISTA);
    await assertFails(setDoc(ref(db, TURISTA, 'A'), favoritoBase(TURISTA, { atractivoId: 'A' })));
    await assertFails(setDoc(ref(db, TURISTA, 'ab'), favoritoBase(TURISTA, { atractivoId: 'ab' })));
  });

  it('TC-078: niega acceso a favoritos de otro usuario', async () => {
    const intruso = como(entorno, OTRO);
    await assertFails(setDoc(ref(intruso, TURISTA), favoritoBase(TURISTA)));
    await assertSucceeds(setDoc(ref(como(entorno, TURISTA)), favoritoBase(TURISTA)));
    await assertFails(getDoc(ref(intruso, TURISTA)));
    await assertFails(deleteDoc(ref(intruso, TURISTA)));
  });

  it('I-2: un intruso no actualiza el favorito existente de otro, ni con fecha posterior', async () => {
    await assertSucceeds(setDoc(ref(como(entorno, TURISTA)), favoritoBase(TURISTA, { fechaUtc: enMinutos(-10) })));
    const intruso = como(entorno, OTRO);
    await assertFails(setDoc(ref(intruso, TURISTA), favoritoBase(TURISTA, { fechaUtc: enMinutos(-1) })));
    await assertFails(updateDoc(ref(intruso, TURISTA), { fechaUtc: enMinutos(-1) }));
    await assertFails(setDoc(ref(intruso, TURISTA), favoritoBase(OTRO, { fechaUtc: enMinutos(-1) })));
  });

  it('niega sin autenticar', async () => {
    const db = anonimo(entorno);
    await assertFails(setDoc(ref(db), favoritoBase(TURISTA)));
    await assertFails(getDoc(ref(db)));
  });

  it('niega suplantar usuarioId o atractivoId distinto del id del documento', async () => {
    const db = como(entorno, TURISTA);
    await assertFails(setDoc(ref(db), favoritoBase(OTRO)));
    await assertFails(setDoc(ref(db), favoritoBase(TURISTA, { atractivoId: 'otro_lugar' })));
  });

  it('niega campos extra, faltantes y tipos incorrectos', async () => {
    const db = como(entorno, TURISTA);
    await assertFails(setDoc(ref(db), favoritoBase(TURISTA, { extra: 1 })));
    const { fechaUtc: _fecha, ...sinFecha } = favoritoBase(TURISTA);
    await assertFails(setDoc(ref(db), sinFecha));
    await assertFails(setDoc(ref(db), favoritoBase(TURISTA, { fechaUtc: 'hoy' })));
  });

  it('niega fecha futura y atractivo inexistente', async () => {
    const db = como(entorno, TURISTA);
    await assertFails(setDoc(ref(db), favoritoBase(TURISTA, { fechaUtc: enMinutos(30) })));
    await assertFails(setDoc(ref(db, TURISTA, 'no_existe'), favoritoBase(TURISTA, {
      atractivoId: 'no_existe',
    })));
  });
});
