// RF-01, TC-078, TC-109: documento de usuario, rol inmutable y sin escalada.
import { describe, it, before, after, beforeEach } from 'node:test';
import {
  doc, getDoc, setDoc, updateDoc, deleteDoc, serverTimestamp, deleteField,
  writeBatch, getDocs, collection, query, limit, where, documentId,
} from 'firebase/firestore';
import {
  crearEntorno, como, anonimo, sembrarBase, atractivoBase, assertFails,
  assertSucceeds, ADMIN, TURISTA, OTRO,
} from './entorno.js';

const NUEVO = 'nuevo1';

const perfilNuevo = (extra = {}) => ({
  nombre: 'Ana',
  correo: `${NUEVO}@example.com`,
  rol: 'turista',
  fechaCreacionUtc: serverTimestamp(),
  ...extra,
});

describe('usuarios/{uid}', () => {
  let entorno;
  before(async () => { entorno = await crearEntorno(); });
  after(async () => { await entorno.cleanup(); });
  beforeEach(async () => {
    await entorno.clearFirestore();
    await sembrarBase(entorno);
  });

  /** Perfil tal como está guardado (lectura de verificación sin reglas). */
  async function leerSinReglas(uid) {
    let datos;
    await entorno.withSecurityRulesDisabled(async (contexto) => {
      datos = (await getDoc(doc(contexto.firestore(), 'usuarios', uid))).data();
    });
    return datos;
  }

  it('el propietario crea su perfil como turista', async () => {
    const db = como(entorno, NUEVO);
    await assertSucceeds(setDoc(doc(db, 'usuarios', NUEVO), perfilNuevo()));
  });

  it('niega crear sin autenticar', async () => {
    await assertFails(setDoc(doc(anonimo(entorno), 'usuarios', NUEVO), perfilNuevo()));
  });

  it('niega crear el perfil de otro usuario (único motivo: el uid no coincide)', async () => {
    // El token del intruso lleva el MISMO correo que el documento: el correo
    // coincide, así que solo el uid distinto puede causar el rechazo.
    const intruso = como(entorno, 'intruso', { email: `${NUEVO}@example.com` });
    await assertFails(setDoc(doc(intruso, 'usuarios', NUEVO), perfilNuevo()));
    // Control: el mismo documento lo crea su propietario.
    await assertSucceeds(setDoc(doc(como(entorno, NUEVO), 'usuarios', NUEVO), perfilNuevo()));
  });

  it('niega crear con un token sin correo', async () => {
    const db = entorno.authenticatedContext(NUEVO).firestore();
    await assertFails(setDoc(doc(db, 'usuarios', NUEVO), perfilNuevo()));
  });

  it('escalada de rol: niega crear con rol administrador', async () => {
    const db = como(entorno, NUEVO);
    await assertFails(
      setDoc(doc(db, 'usuarios', NUEVO), perfilNuevo({ rol: 'administrador' })),
    );
  });

  it('niega crear con campos extra', async () => {
    const db = como(entorno, NUEVO);
    await assertFails(setDoc(doc(db, 'usuarios', NUEVO), perfilNuevo({ premium: true })));
  });

  it('niega crear con tipos incorrectos o nombre fuera de rango', async () => {
    const db = como(entorno, NUEVO);
    await assertFails(setDoc(doc(db, 'usuarios', NUEVO), perfilNuevo({ nombre: 42 })));
    await assertFails(setDoc(doc(db, 'usuarios', NUEVO), perfilNuevo({ nombre: '' })));
    await assertFails(setDoc(doc(db, 'usuarios', NUEVO), perfilNuevo({ nombre: 'a'.repeat(81) })));
  });

  it('niega crear con un correo distinto al del token', async () => {
    const db = como(entorno, NUEVO);
    await assertFails(
      setDoc(doc(db, 'usuarios', NUEVO), perfilNuevo({ correo: 'otro@example.com' })),
    );
  });

  it('niega crear con una fecha de creación del cliente', async () => {
    const db = como(entorno, NUEVO);
    await assertFails(
      setDoc(doc(db, 'usuarios', NUEVO), perfilNuevo({ fechaCreacionUtc: new Date('2020-01-01') })),
    );
  });

  it('el propietario lee su perfil; otro usuario y anónimo no', async () => {
    await assertSucceeds(getDoc(doc(como(entorno, TURISTA), 'usuarios', TURISTA)));
    await assertFails(getDoc(doc(como(entorno, OTRO), 'usuarios', TURISTA)));
    await assertFails(getDoc(doc(anonimo(entorno), 'usuarios', TURISTA)));
  });

  it('TC-078: no puede modificar el perfil de otro usuario', async () => {
    const db = como(entorno, OTRO);
    await assertFails(updateDoc(doc(db, 'usuarios', TURISTA), { nombre: 'Hackeado' }));
  });

  it('puede cambiar su nombre', async () => {
    const db = como(entorno, TURISTA);
    await assertSucceeds(updateDoc(doc(db, 'usuarios', TURISTA), { nombre: 'Nuevo nombre' }));
  });

  it('escalada de rol: niega cambiar su propio rol', async () => {
    const db = como(entorno, TURISTA);
    await assertFails(updateDoc(doc(db, 'usuarios', TURISTA), { rol: 'administrador' }));
  });

  it('niega cambiar correo o fecha de creación', async () => {
    const db = como(entorno, TURISTA);
    await assertFails(updateDoc(doc(db, 'usuarios', TURISTA), { correo: 'x@example.com' }));
    await assertFails(updateDoc(doc(db, 'usuarios', TURISTA), { fechaCreacionUtc: serverTimestamp() }));
  });

  it('niega agregar campos al actualizar', async () => {
    const db = como(entorno, TURISTA);
    await assertFails(updateDoc(doc(db, 'usuarios', TURISTA), { nombre: 'Ok', extra: 1 }));
  });

  it('niega borrar el perfil', async () => {
    await assertFails(deleteDoc(doc(como(entorno, TURISTA), 'usuarios', TURISTA)));
  });

  it('B-1: get del perfil ajeno denegado, también para el administrador', async () => {
    for (const uid of [OTRO, ADMIN]) {
      await assertFails(getDoc(doc(como(entorno, uid), 'usuarios', TURISTA)));
    }
  });

  it('B-1: list de usuarios denegado (propio, ajeno y administrador)', async () => {
    for (const uid of [TURISTA, OTRO, ADMIN]) {
      const db = como(entorno, uid);
      await assertFails(getDocs(query(collection(db, 'usuarios'), limit(10))));
      await assertFails(getDocs(query(
        collection(db, 'usuarios'), where(documentId(), '==', TURISTA), limit(1),
      )));
    }
  });

  it('B-1 escalada: setDoc completo, merge y deleteField del rol se deniegan', async () => {
    const db = como(entorno, TURISTA);
    const ref = doc(db, 'usuarios', TURISTA);
    const completo = {
      nombre: 'Prueba', correo: `${TURISTA}@example.com`, rol: 'administrador',
      fechaCreacionUtc: serverTimestamp(),
    };
    await assertFails(setDoc(ref, completo));
    await assertFails(setDoc(ref, { rol: 'administrador' }, { merge: true }));
    await assertFails(setDoc(ref, { rol: deleteField() }, { merge: true }));
    await assertFails(updateDoc(ref, { rol: deleteField() }));
    if ((await leerSinReglas(TURISTA)).rol !== 'turista') throw new Error('el rol cambió');
  });

  it('B-1: el administrador no puede promover (ni editar) a otro usuario desde el cliente', async () => {
    const db = como(entorno, ADMIN);
    const ref = doc(db, 'usuarios', TURISTA);
    await assertFails(updateDoc(ref, { rol: 'administrador' }));
    await assertFails(updateDoc(ref, { nombre: 'Editado' }));
    await assertFails(setDoc(ref, { rol: 'administrador' }, { merge: true }));
  });

  it('B-1: un lote que cambia el propio rol y escribe el catálogo se deniega completo', async () => {
    const db = como(entorno, TURISTA);
    const lote = writeBatch(db);
    lote.update(doc(db, 'usuarios', TURISTA), { rol: 'administrador' });
    lote.set(doc(db, 'atractivos', 'museo_lote'), atractivoBase(TURISTA, 1));
    await assertFails(lote.commit());

    // Variante: el cambio de nombre (permitido) no arrastra la escritura del catálogo.
    const otro = writeBatch(db);
    otro.update(doc(db, 'usuarios', TURISTA), { nombre: 'Nuevo' });
    otro.set(doc(db, 'atractivos', 'museo_lote'), atractivoBase(TURISTA, 1));
    await assertFails(otro.commit());
    if ((await leerSinReglas(TURISTA)).nombre !== 'Prueba') throw new Error('el lote se aplicó parcialmente');
  });

  it('B-1: niega actualizar el nombre vacío, de 81 caracteres o que no es texto', async () => {
    const ref = doc(como(entorno, TURISTA), 'usuarios', TURISTA);
    await assertFails(updateDoc(ref, { nombre: '' }));
    await assertFails(updateDoc(ref, { nombre: 'a'.repeat(81) }));
    await assertFails(updateDoc(ref, { nombre: 42 }));
    await assertSucceeds(updateDoc(ref, { nombre: 'a'.repeat(80) }));
  });
});
