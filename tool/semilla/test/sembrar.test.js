// Prueba de la siembra contra el emulador de Firestore (FIRESTORE_EMULATOR_HOST
// lo define `firebase emulators:exec`). Nunca toca un proyecto real.
import { describe, it, before, after, beforeEach } from 'node:test';
import assert from 'node:assert/strict';
import { initializeApp, deleteApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';
import {
  cargarAtractivos, sembrar, principal, leerArgumentos, comprobarDestino, validar,
  proyectoDestino,
} from '../sembrar.js';

const PROYECTO = 'demo-smart-tourism';

describe('siembra del catalogo', () => {
  let app;
  let db;
  before(() => {
    assert.ok(process.env.FIRESTORE_EMULATOR_HOST, 'ejecuta con el emulador de Firestore');
    app = initializeApp({ projectId: PROYECTO }, 'prueba-semilla');
    db = getFirestore(app);
  });
  after(async () => { await deleteApp(app); });
  beforeEach(async () => { await db.recursiveDelete(db.collection('atractivos')); });

  it('el JSON tiene los 5 atractivos de Quito, validos', () => {
    const lista = cargarAtractivos();
    assert.equal(lista.length, 5);
    assert.deepEqual(
      lista.map((a) => a.id).sort(),
      ['basilica_voto_nacional', 'iglesia_compania_jesus', 'mitad_del_mundo',
        'monumento_independencia', 'virgen_panecillo'],
    );
  });

  it('crea los 5 con version 1, fecha del servidor y actualizadoPor', async () => {
    const resumen = await sembrar(db, cargarAtractivos());
    assert.deepEqual(resumen, { creados: 5, actualizados: 0, omitidos: 0 });
    const doc = await db.collection('atractivos').doc('basilica_voto_nacional').get();
    assert.equal(doc.data().version, 1);
    assert.equal(doc.data().actualizadoPor, 'semilla');
    assert.ok(doc.data().fechaActualizacionUtc.toDate() instanceof Date);
    assert.equal(doc.data().id, undefined, 'el id va en la ruta, no en el documento');
  });

  it('es idempotente: repetir omite los existentes y no cambia la version', async () => {
    await sembrar(db, cargarAtractivos());
    const resumen = await sembrar(db, cargarAtractivos());
    assert.deepEqual(resumen, { creados: 0, actualizados: 0, omitidos: 5 });
    const doc = await db.collection('atractivos').doc('mitad_del_mundo').get();
    assert.equal(doc.data().version, 1);
  });

  it('no pisa la edicion de un administrador sin --actualizar', async () => {
    await sembrar(db, cargarAtractivos());
    await db.collection('atractivos').doc('mitad_del_mundo').update({ nombre: 'Editado', version: 2 });
    await sembrar(db, cargarAtractivos());
    const doc = await db.collection('atractivos').doc('mitad_del_mundo').get();
    assert.equal(doc.data().nombre, 'Editado');
  });

  it('--actualizar reescribe con version + 1', async () => {
    await sembrar(db, cargarAtractivos());
    const resumen = await sembrar(db, cargarAtractivos(), { actualizar: true });
    assert.deepEqual(resumen, { creados: 0, actualizados: 5, omitidos: 0 });
    const doc = await db.collection('atractivos').doc('mitad_del_mundo').get();
    assert.equal(doc.data().version, 2);
  });

  it('I-3: --actualizar aborta si el documento existente no tiene version valida', async () => {
    await sembrar(db, cargarAtractivos());
    const ref = db.collection('atractivos').doc('mitad_del_mundo');
    await ref.set({ nombre: 'Sin version' });
    await assert.rejects(
      sembrar(db, cargarAtractivos(), { actualizar: true }),
      /version valida/,
    );
    assert.equal((await ref.get()).data().nombre, 'Sin version');
    await ref.update({ version: 'dos' });
    await assert.rejects(sembrar(db, cargarAtractivos(), { actualizar: true }), /version valida/);
  });

  it('dry-run (por defecto) no escribe nada', async () => {
    const salida = [];
    await principal([], process.env, (m) => salida.push(m));
    const snap = await db.collection('atractivos').get();
    assert.equal(snap.size, 0);
    assert.match(salida.join('\n'), /DRY-RUN/);
  });

  it('con --confirmar escribe en el emulador', async () => {
    const resumen = await principal(['--confirmar', '--proyecto', PROYECTO], process.env, () => {});
    assert.equal(resumen.creados, 5);
    assert.equal((await db.collection('atractivos').get()).size, 5);
  });
});

describe('proteccion contra escrituras accidentales', () => {
  it('contra un proyecto real exige --proyecto y credenciales', () => {
    assert.throws(() => comprobarDestino({}, undefined), /--proyecto/);
    assert.throws(() => comprobarDestino({}, 'smart-tourism-ar'), /GOOGLE_APPLICATION_CREDENTIALS/);
    assert.doesNotThrow(() => comprobarDestino({ GOOGLE_APPLICATION_CREDENTIALS: 'x' }, 'smart-tourism-ar'));
    assert.doesNotThrow(() => comprobarDestino({ FIRESTORE_EMULATOR_HOST: '127.0.0.1:8080' }, undefined));
  });

  it('el dry-run contra un proyecto real no necesita credenciales ni conecta', async () => {
    const salida = [];
    const resumen = await principal(['--proyecto', 'smart-tourism-ar'], {}, (m) => salida.push(m));
    assert.deepEqual(resumen, { creados: 0, actualizados: 0, omitidos: 0 });
    assert.match(salida.join('\n'), /PROYECTO REAL smart-tourism-ar/);
  });

  it('B-4: el proyecto sale solo de --proyecto; GCLOUD_PROJECT solo con el emulador', () => {
    assert.equal(proyectoDestino({ proyecto: 'a' }, { GCLOUD_PROJECT: 'b' }), 'a');
    assert.equal(proyectoDestino({}, { GCLOUD_PROJECT: 'proyecto-real' }), undefined);
    assert.equal(
      proyectoDestino({}, { GCLOUD_PROJECT: 'demo-x', FIRESTORE_EMULATOR_HOST: '127.0.0.1:8080' }),
      'demo-x',
    );
  });

  it('B-4: sin --proyecto, un GCLOUD_PROJECT real no se usa como destino', async () => {
    const salida = [];
    await principal([], { GCLOUD_PROJECT: 'proyecto-real' }, (m) => salida.push(m));
    assert.doesNotMatch(salida.join('\n'), /proyecto-real/);
    await assert.rejects(
      principal(['--confirmar'], { GCLOUD_PROJECT: 'proyecto-real' }, () => {}),
      /--proyecto/,
    );
  });

  it('B-4: --dry-run gana siempre sobre --confirmar, en cualquier orden', async () => {
    assert.equal(leerArgumentos(['--confirmar', '--dry-run']).confirmar, false);
    assert.equal(leerArgumentos(['--dry-run', '--confirmar']).confirmar, false);
    assert.equal(leerArgumentos(['--confirmar']).confirmar, true);
    const salida = [];
    const resumen = await principal(
      ['--dry-run', '--confirmar', '--proyecto', 'smart-tourism-ar'], {}, (m) => salida.push(m),
    );
    assert.deepEqual(resumen, { creados: 0, actualizados: 0, omitidos: 0 });
    assert.match(salida.join('\n'), /DRY-RUN/);
  });

  it('rechaza argumentos desconocidos y atractivos invalidos', () => {
    assert.throws(() => leerArgumentos(['--forzar']), /desconocido/);
    assert.throws(() => validar({ id: 'X' }), /invalido/);
  });
});

describe('B-4: validar() replica los limites de las reglas', () => {
  const base = () => structuredClone(cargarAtractivos()[0]);
  const rechaza = (mutar, patron) => {
    const a = base();
    mutar(a);
    assert.throws(() => validar(a), patron);
  };

  it('acepta los atractivos de la semilla y un documento maximo', () => {
    cargarAtractivos().forEach(validar);
    const a = base();
    a.descripcionHistorica = 'h'.repeat(5000);
    a.descripcionCultural = 'c'.repeat(5000);
    a.textoNarracion = 't'.repeat(5000);
    a.imagenes = Array.from({ length: 10 }, (_, orden) => ({ orden, rutaAsset: `a${orden}.jpg` }));
    a.contenidoAr = { titulo: 'T', datosClave: Array(5).fill('x'.repeat(140)), modelo3dUrl: 'https://a.org/m.glb' };
    assert.doesNotThrow(() => validar(a));
  });

  it('limita textoNarracion y descripcionCultural a 5000', () => {
    rechaza((a) => { a.textoNarracion = 't'.repeat(5001); }, /textoNarracion/);
    rechaza((a) => { a.descripcionCultural = 'c'.repeat(5001); }, /descripcionCultural/);
    rechaza((a) => { a.descripcionHistorica = 'h'.repeat(5001); }, /descripcionHistorica/);
  });

  it('rechaza campos extra, en el atractivo, en imagenes y en contenidoAr', () => {
    rechaza((a) => { a.rol = 'administrador'; }, /campos desconocidos/);
    rechaza((a) => { a.imagenes = [{ orden: 0, rutaAsset: 'a', extra: 1 }]; }, /imagenes/);
    rechaza((a) => { a.contenidoAr = { titulo: 'T', datosClave: [], extra: 1 }; }, /contenidoAr/);
  });

  it('rechaza una url que no es https aunque haya rutaAsset', () => {
    rechaza((a) => { a.imagenes = [{ orden: 0, rutaAsset: 'a.jpg', url: 'http://x.org/a.jpg' }]; }, /imagenes/);
    rechaza((a) => { a.imagenes = [{ orden: 0, rutaAsset: 'a.jpg', url: 'javascript:alert(1)' }]; }, /imagenes/);
    rechaza((a) => { a.imagenes = [{ orden: 0, url: `https://x.org/${'a'.repeat(500)}` }]; }, /imagenes/);
    rechaza((a) => { a.contenidoAr.modelo3dUrl = 'http://x.org/m.glb'; }, /contenidoAr/);
  });

  it('rechaza imagenes sin origen, demasiadas o con orden invalido', () => {
    rechaza((a) => { a.imagenes = [{ orden: 0 }]; }, /imagenes/);
    rechaza((a) => { a.imagenes = Array.from({ length: 11 }, (_, orden) => ({ orden, rutaAsset: 'a' })); }, /imagenes/);
    rechaza((a) => { a.imagenes = [{ orden: -1, rutaAsset: 'a' }]; }, /imagenes/);
  });

  it('rechaza contenidoAr fuera de limites y un atractivo que no es objeto', () => {
    rechaza((a) => { a.contenidoAr = { titulo: 'T', datosClave: Array(6).fill('x') }; }, /contenidoAr/);
    rechaza((a) => { a.contenidoAr = { titulo: 'T', datosClave: ['x'.repeat(141)] }; }, /contenidoAr/);
    assert.throws(() => validar(null), /invalido/);
  });

  it('I-3: rechaza saltos de linea en datos clave, url y rutaAsset (las reglas los niegan)', () => {
    for (const salto of ['\n', '\r']) {
      rechaza((a) => { a.contenidoAr = { titulo: 'T', datosClave: [`a${salto}b`] }; }, /contenidoAr/);
      rechaza((a) => { a.imagenes = [{ orden: 0, url: `https://x.org/a${salto}b` }]; }, /imagenes/);
      rechaza((a) => { a.imagenes = [{ orden: 0, rutaAsset: `a${salto}b.jpg` }]; }, /imagenes/);
      rechaza((a) => { a.contenidoAr = { titulo: 'T', datosClave: ['a'], modelo3dUrl: `https://x.org/m${salto}.glb` }; }, /contenidoAr/);
    }
  });
});
