// TC-109: lo no declarado queda denegado, también para el administrador.
import { describe, it, before, after, beforeEach } from 'node:test';
import { doc, getDoc, setDoc, getDocs, collection } from 'firebase/firestore';
import {
  crearEntorno, como, anonimo, sembrarBase, assertFails, ADMIN, TURISTA,
} from './entorno.js';

describe('denegado por defecto', () => {
  let entorno;
  before(async () => { entorno = await crearEntorno(); });
  after(async () => { await entorno.cleanup(); });
  beforeEach(async () => {
    await entorno.clearFirestore();
    await sembrarBase(entorno);
  });

  it('niega una colección no declarada (lectura y escritura)', async () => {
    for (const uid of [TURISTA, ADMIN]) {
      const db = como(entorno, uid);
      await assertFails(setDoc(doc(db, 'configuracion', 'global'), { a: 1 }));
      await assertFails(getDoc(doc(db, 'configuracion', 'global')));
    }
    await assertFails(setDoc(doc(anonimo(entorno), 'configuracion', 'global'), { a: 1 }));
  });

  it('niega subcolecciones no declaradas, incluida la de rutas (S-01)', async () => {
    const db = como(entorno, TURISTA);
    await assertFails(setDoc(doc(db, 'usuarios', TURISTA, 'rutas', 'r1'), { a: 1 }));
    await assertFails(setDoc(doc(db, 'usuarios', TURISTA, 'secretos', 's1'), { a: 1 }));
    await assertFails(setDoc(doc(db, 'atractivos', 'basilica_voto_nacional', 'comentarios', 'c1'), { a: 1 }));
  });

  it('niega listar toda la colección de usuarios', async () => {
    await assertFails(getDocs(collection(como(entorno, TURISTA), 'usuarios')));
  });
});
