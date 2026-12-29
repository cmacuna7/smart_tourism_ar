// RF-02, RF-09, TC-080, TC-081, TC-083, TC-109: el catálogo solo lo escribe un
// administrador cuyo rol se lee del documento usuarios/{uid}.
import { describe, it, before, after, beforeEach } from 'node:test';
import {
  doc, getDoc, getDocs, collection, setDoc, updateDoc, deleteDoc, query, limit,
} from 'firebase/firestore';
import {
  crearEntorno, como, anonimo, sembrarBase, atractivoBase, assertFails,
  assertSucceeds, ADMIN, TURISTA, ATRACTIVO,
} from './entorno.js';

const NUEVO = 'museo_nuevo';

describe('atractivos/{id}', () => {
  let entorno;
  before(async () => { entorno = await crearEntorno(); });
  after(async () => { await entorno.cleanup(); });
  beforeEach(async () => {
    await entorno.clearFirestore();
    await sembrarBase(entorno);
  });

  const crearComoAdmin = (datos, id = NUEVO) =>
    setDoc(doc(como(entorno, ADMIN), 'atractivos', id), datos);

  it('lectura: cualquier autenticado lee el catálogo; el anónimo no', async () => {
    await assertSucceeds(getDoc(doc(como(entorno, TURISTA), 'atractivos', ATRACTIVO)));
    await assertSucceeds(getDocs(query(collection(como(entorno, TURISTA), 'atractivos'), limit(100))));
    await assertFails(getDoc(doc(anonimo(entorno), 'atractivos', ATRACTIVO)));
  });

  it('M-1: list solo con limit <= 100; sin límite o con más se deniega', async () => {
    const coleccion = collection(como(entorno, TURISTA), 'atractivos');
    await assertSucceeds(getDocs(query(coleccion, limit(1))));
    await assertFails(getDocs(query(coleccion, limit(101))));
    await assertFails(getDocs(coleccion));
  });

  it('B-1: el anónimo no puede listar el catálogo', async () => {
    await assertFails(getDocs(query(collection(anonimo(entorno), 'atractivos'), limit(10))));
  });

  it('TC-080: el administrador crea un atractivo válido', async () => {
    await assertSucceeds(crearComoAdmin(atractivoBase(ADMIN)));
  });

  it('el administrador crea con imágenes y contenido AR válidos', async () => {
    await assertSucceeds(crearComoAdmin(atractivoBase(ADMIN, 1, {
      direccion: 'Centro Histórico',
      etiquetaModelo: NUEVO,
      imagenes: [
        { orden: 0, rutaAsset: 'assets/imagenes/atractivos/a.jpg' },
        { orden: 1, url: 'https://ejemplo.org/a.jpg' },
      ],
      contenidoAr: { titulo: 'Título', datosClave: ['Uno', 'Dos'] },
    })));
  });

  it('TC-081: el administrador edita con version + 1', async () => {
    const ref = doc(como(entorno, ADMIN), 'atractivos', ATRACTIVO);
    await assertSucceeds(setDoc(ref, atractivoBase(ADMIN, 2, { nombre: 'Editado' })));
  });

  it('niega editar sin avanzar la versión o saltándola', async () => {
    const ref = doc(como(entorno, ADMIN), 'atractivos', ATRACTIVO);
    await assertFails(setDoc(ref, atractivoBase(ADMIN, 1)));
    await assertFails(setDoc(ref, atractivoBase(ADMIN, 3)));
  });

  it('TC-083: un turista no puede crear ni editar el catálogo', async () => {
    const db = como(entorno, TURISTA);
    await assertFails(setDoc(doc(db, 'atractivos', NUEVO), atractivoBase(TURISTA)));
    await assertFails(setDoc(doc(db, 'atractivos', ATRACTIVO), atractivoBase(TURISTA, 2)));
    await assertFails(updateDoc(doc(db, 'atractivos', ATRACTIVO), { nombre: 'X', version: 2 }));
  });

  it('un anónimo no puede escribir', async () => {
    await assertFails(setDoc(doc(anonimo(entorno), 'atractivos', NUEVO), atractivoBase('x')));
  });

  it('admin falso: un claim "admin" en el token no concede el rol', async () => {
    const db = como(entorno, TURISTA, { admin: true, rol: 'administrador' });
    await assertFails(setDoc(doc(db, 'atractivos', NUEVO), atractivoBase(TURISTA)));
  });

  it('admin falso: un usuario sin documento de perfil no es administrador', async () => {
    const db = como(entorno, 'sin_perfil');
    await assertFails(setDoc(doc(db, 'atractivos', NUEVO), atractivoBase('sin_perfil')));
  });

  it('niega borrar, incluso al administrador (baja lógica)', async () => {
    await assertFails(deleteDoc(doc(como(entorno, ADMIN), 'atractivos', ATRACTIVO)));
  });

  it('niega ids que no cumplen el slug', async () => {
    await assertFails(crearComoAdmin(atractivoBase(ADMIN), 'ab'));
    await assertFails(crearComoAdmin(atractivoBase(ADMIN), 'Con-Mayusculas'));
  });

  it('niega crear con version distinta de 1', async () => {
    await assertFails(crearComoAdmin(atractivoBase(ADMIN, 2)));
  });

  it('niega campos extra, tipos incorrectos y rangos inválidos', async () => {
    await assertFails(crearComoAdmin(atractivoBase(ADMIN, 1, { extra: true })));
    await assertFails(crearComoAdmin(atractivoBase(ADMIN, 1, { nombre: 7 })));
    await assertFails(crearComoAdmin(atractivoBase(ADMIN, 1, { nombre: '' })));
    await assertFails(crearComoAdmin(atractivoBase(ADMIN, 1, { nombre: 'a'.repeat(121) })));
    await assertFails(crearComoAdmin(atractivoBase(ADMIN, 1, { latitud: 91 })));
    await assertFails(crearComoAdmin(atractivoBase(ADMIN, 1, { longitud: -181 })));
    await assertFails(crearComoAdmin(atractivoBase(ADMIN, 1, { latitud: '0' })));
    await assertFails(crearComoAdmin(atractivoBase(ADMIN, 1, { categoria: 'parque' })));
    await assertFails(crearComoAdmin(atractivoBase(ADMIN, 1, { idioma: 'en' })));
    await assertFails(crearComoAdmin(atractivoBase(ADMIN, 1, { activo: 'si' })));
    await assertFails(crearComoAdmin(atractivoBase(ADMIN, 1, { textoNarracion: 'a'.repeat(5001) })));
  });

  it('niega cada campo obligatorio faltante (sin hasAll: la lectura falla y deniega)', async () => {
    for (const campo of [
      'nombre', 'descripcionHistorica', 'descripcionCultural', 'categoria', 'latitud',
      'longitud', 'textoNarracion', 'idioma', 'activo', 'version',
      'fechaActualizacionUtc', 'actualizadoPor',
    ]) {
      const { [campo]: _quitado, ...incompleto } = atractivoBase(ADMIN, 1);
      await assertFails(crearComoAdmin(incompleto, `falta_${campo.toLowerCase()}`));
    }
  });

  it('niega fecha del cliente y actualizadoPor ajeno', async () => {
    await assertFails(crearComoAdmin(atractivoBase(ADMIN, 1, { fechaActualizacionUtc: new Date() })));
    await assertFails(crearComoAdmin(atractivoBase(TURISTA)));
  });

  it('TC-085: niega imágenes inválidas (http, sin origen, demasiadas)', async () => {
    const imagenes = (lista) => atractivoBase(ADMIN, 1, { imagenes: lista });
    await assertFails(crearComoAdmin(imagenes([{ orden: 0, url: 'http://ejemplo.org/a.jpg' }])));
    await assertFails(crearComoAdmin(imagenes([{ orden: 0 }])));
    await assertFails(crearComoAdmin(imagenes([{ orden: 0, rutaAsset: 'a', otro: 1 }])));
    await assertFails(crearComoAdmin(imagenes(
      Array.from({ length: 11 }, (_, orden) => ({ orden, rutaAsset: `a${orden}` })),
    )));
  });

  it('niega contenido AR inválido (más de 5 datos o dato muy largo)', async () => {
    const ar = (c) => atractivoBase(ADMIN, 1, { contenidoAr: c });
    await assertFails(crearComoAdmin(ar({ titulo: 'T', datosClave: ['1', '2', '3', '4', '5', '6'] })));
    await assertFails(crearComoAdmin(ar({ titulo: 'T', datosClave: ['a'.repeat(141)] })));
    await assertFails(crearComoAdmin(ar({ titulo: '', datosClave: [] })));
  });

  it('B-1: niega que el administrador edite con contenido inválido (update valida)', async () => {
    const ref = doc(como(entorno, ADMIN), 'atractivos', ATRACTIVO);
    await assertFails(setDoc(ref, atractivoBase(ADMIN, 2, { nombre: '' })));
    await assertFails(setDoc(ref, atractivoBase(ADMIN, 2, { latitud: 95 })));
    await assertFails(setDoc(ref, atractivoBase(ADMIN, 2, { extra: true })));
    await assertFails(setDoc(ref, atractivoBase(ADMIN, 2, {
      contenidoAr: { titulo: 'T', datosClave: ['1', '2', '3', '4', '5', '6'] },
    })));
    await assertFails(setDoc(ref, atractivoBase(ADMIN, 2, {
      imagenes: [{ orden: 0, url: 'http://ejemplo.org/a.jpg' }],
    })));
    await assertSucceeds(setDoc(ref, atractivoBase(ADMIN, 2)));
  });

  it('B-1: niega modelo3dUrl con http o de más de 500 caracteres', async () => {
    const ar = (modelo3dUrl) => atractivoBase(ADMIN, 1, {
      contenidoAr: { titulo: 'T', datosClave: ['a'], modelo3dUrl },
    });
    await assertFails(crearComoAdmin(ar('http://ejemplo.org/m.glb')));
    await assertFails(crearComoAdmin(ar(`https://ejemplo.org/${'a'.repeat(490)}`)));
    await assertFails(crearComoAdmin(ar(7)));
    await assertSucceeds(crearComoAdmin(ar('https://ejemplo.org/m.glb')));
  });

  it('B-1: niega una imagen inválida en la posición 9 (la décima)', async () => {
    const lista = (ultima) => [
      ...Array.from({ length: 9 }, (_, orden) => ({ orden, rutaAsset: `a${orden}.jpg` })),
      ultima,
    ];
    const imagenes = (l) => atractivoBase(ADMIN, 1, { imagenes: l });
    await assertFails(crearComoAdmin(imagenes(lista({ orden: 9, url: 'http://x.org/a.jpg' }))));
    await assertFails(crearComoAdmin(imagenes(lista({ orden: 9 }))));
    await assertFails(crearComoAdmin(imagenes(lista({ orden: 9 }))));
    await assertFails(crearComoAdmin(imagenes(lista({ orden: '9', rutaAsset: 'a' }))));
    await assertSucceeds(crearComoAdmin(imagenes(lista({ orden: 9, rutaAsset: 'a9.jpg' }))));
  });

  it('I-2: niega rutaAsset válido junto a una url http, y rutaAsset no válido', async () => {
    const imagenes = (lista) => atractivoBase(ADMIN, 1, { imagenes: lista });
    await assertFails(crearComoAdmin(imagenes([
      { orden: 0, rutaAsset: 'assets/a.jpg', url: 'http://ejemplo.org/a.jpg' },
    ])));
    await assertFails(crearComoAdmin(imagenes([{ orden: 0, rutaAsset: 7 }])));
    await assertFails(crearComoAdmin(imagenes([{ orden: 0, rutaAsset: '' }])));
    await assertFails(crearComoAdmin(imagenes([{ orden: 0, rutaAsset: 'a'.repeat(201) }])));
    await assertSucceeds(crearComoAdmin(imagenes([
      { orden: 0, rutaAsset: 'a'.repeat(200), url: 'https://ejemplo.org/a.jpg' },
    ])));
  });

  it('I-2: niega datos clave que no son texto y tipos incorrectos de imagenes y contenidoAr', async () => {
    const ar = (c) => atractivoBase(ADMIN, 1, { contenidoAr: c });
    await assertFails(crearComoAdmin(ar({ titulo: 'T', datosClave: [5] })));
    await assertFails(crearComoAdmin(ar({ titulo: 'T', datosClave: ['ok', { a: 1 }] })));
    await assertFails(crearComoAdmin(ar({ titulo: 'T', datosClave: 'no es lista' })));
    await assertFails(crearComoAdmin(ar('texto')));
    await assertFails(crearComoAdmin(ar(null)));
    await assertFails(crearComoAdmin(ar({ titulo: 'T', datosClave: ['a'], extra: 1 })));
    await assertFails(crearComoAdmin(atractivoBase(ADMIN, 1, { imagenes: 'no es lista' })));
    await assertFails(crearComoAdmin(atractivoBase(ADMIN, 1, { imagenes: { 0: { orden: 0, rutaAsset: 'a' } } })));
  });

  it('B-1: documento máximo válido (10 imágenes, 5 datos, textos de 5000) no excede los límites de las reglas', async () => {
    const maximo = (version) => atractivoBase(ADMIN, version, {
      nombre: 'n'.repeat(120),
      descripcionHistorica: 'h'.repeat(5000),
      descripcionCultural: 'c'.repeat(5000),
      textoNarracion: 't'.repeat(5000),
      direccion: 'd'.repeat(200),
      etiquetaModelo: 'e'.repeat(64),
      imagenes: Array.from({ length: 10 }, (_, orden) => (
        orden % 2 === 0
          ? { orden, rutaAsset: `assets/${'r'.repeat(180)}${orden}.jpg` }
          : { orden, url: `https://ejemplo.org/${'u'.repeat(450)}${orden}.jpg` }
      )),
      contenidoAr: {
        titulo: 'T'.repeat(120),
        datosClave: Array.from({ length: 5 }, () => 'x'.repeat(140)),
        modelo3dUrl: `https://ejemplo.org/${'m'.repeat(470)}.glb`,
      },
    });
    await assertSucceeds(crearComoAdmin(maximo(1), 'maximo_valido'));
    await assertSucceeds(
      setDoc(doc(como(entorno, ADMIN), 'atractivos', 'maximo_valido'), maximo(2)),
    );
  });
});
