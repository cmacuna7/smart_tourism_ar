// El contenido de tool/semilla/atractivos.json debe cumplir las reglas del
// catalogo: se escribe como administrador (con las reglas activas), con los
// mismos campos que anade sembrar.js.
import { describe, it, before, after, beforeEach } from 'node:test';
import { readFileSync } from 'node:fs';
import { doc, setDoc, serverTimestamp } from 'firebase/firestore';
import {
  crearEntorno, como, sembrarBase, assertSucceeds, ADMIN,
} from './entorno.js';

const semilla = JSON.parse(
  readFileSync(new URL('../../../tool/semilla/atractivos.json', import.meta.url), 'utf8'),
);

describe('catalogo semilla frente a las reglas', () => {
  let entorno;
  before(async () => { entorno = await crearEntorno(); });
  after(async () => { await entorno.cleanup(); });
  beforeEach(async () => {
    await entorno.clearFirestore();
    await sembrarBase(entorno, { conAtractivo: false });
  });

  for (const { id, ...campos } of semilla) {
    it(`${id} es un documento valido para el administrador`, async () => {
      const ref = doc(como(entorno, ADMIN), 'atractivos', id);
      await assertSucceeds(setDoc(ref, {
        ...campos,
        version: 1,
        fechaActualizacionUtc: serverTimestamp(),
        actualizadoPor: ADMIN,
      }));
    });
  }
});
