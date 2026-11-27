import 'package:smart_tourism_ar/core/domain/value_objects/coordenada.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/contenido_ar.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/imagen_atractivo.dart';

// BORRADOR DE CONTENIDO: los textos son fácticos y deliberadamente generales,
// pero deben ser revisados por el equipo antes de publicarse. Los archivos de
// imagen referenciados aún no existen en `assets/imagenes/atractivos/`.

/// Fecha fija de la semilla (determinista para pruebas y siembra).
final DateTime kFechaSemillaUtc = DateTime.utc(2026, 11, 26);

const String _rutaImagenes = 'assets/imagenes/atractivos';

ImagenAtractivo _imagenPrincipal(String id) =>
    ImagenAtractivo(orden: 0, rutaAsset: '$_rutaImagenes/$id.jpg');

/// Los 5 atractivos de Quito del MVP (docs/01, sección 1.3). El `id`
/// coincide con la etiqueta del modelo TFLite (docs/03, sección 5.3).
final List<AtractivoTuristico> atractivosSemilla = [
  AtractivoTuristico(
    id: 'basilica_voto_nacional',
    nombre: 'Basílica del Voto Nacional',
    descripcionHistorica:
        'Templo católico de estilo neogótico ubicado en el Centro Histórico '
        'de Quito. Su construcción comenzó a finales del siglo XIX y se la '
        'considera una de las mayores basílicas neogóticas de América. Sus '
        'torres y su fachada son un referente del paisaje urbano de la '
        'ciudad.',
    descripcionCultural:
        'Es un lugar de referencia religiosa y cultural para Quito. Su '
        'decoración incorpora figuras de animales de la fauna ecuatoriana en '
        'lugar de las gárgolas tradicionales del gótico europeo, una '
        'adaptación que une la arquitectura importada con la identidad local.',
    categoria: CategoriaAtractivo.sitioHistorico,
    ubicacion: const Coordenada(latitud: -0.2150, longitud: -78.5075),
    direccion: 'Centro Histórico de Quito',
    imagenes: [_imagenPrincipal('basilica_voto_nacional')],
    contenidoAr: ContenidoAr(
      titulo: 'Basílica del Voto Nacional',
      datosClave: [
        'Estilo neogótico',
        'Construcción iniciada a finales del siglo XIX',
        'Decoración con fauna ecuatoriana',
      ],
    ),
    textoNarracion:
        'Estás frente a la Basílica del Voto Nacional, en el Centro Histórico '
        'de Quito. Es un templo de estilo neogótico cuya construcción '
        'comenzó a finales del siglo XIX y se la considera una de las '
        'basílicas neogóticas más grandes de América. Una de sus '
        'particularidades es que, en lugar de las gárgolas tradicionales, '
        'incorpora figuras de animales de la fauna ecuatoriana.',
    etiquetaModelo: 'basilica_voto_nacional',
    idioma: 'es',
    activo: true,
    version: 1,
    fechaActualizacionUtc: kFechaSemillaUtc,
  ),
  AtractivoTuristico(
    id: 'iglesia_compania_jesus',
    nombre: 'Iglesia de la Compañía de Jesús',
    descripcionHistorica:
        'Iglesia de la orden jesuita situada en el Centro Histórico de '
        'Quito, construida durante el periodo colonial entre los siglos XVII '
        'y XVIII. Es una de las obras más representativas del barroco '
        'quiteño.',
    descripcionCultural:
        'Su fachada de piedra tallada y su interior, ricamente decorado con '
        'pan de oro, muestran la fusión de la tradición europea con la mano '
        'de obra y los motivos locales, característica de la llamada Escuela '
        'Quiteña. Es una de las iglesias más visitadas del casco colonial.',
    categoria: CategoriaAtractivo.sitioHistorico,
    ubicacion: const Coordenada(latitud: -0.2208, longitud: -78.5137),
    direccion: 'Centro Histórico de Quito',
    imagenes: [_imagenPrincipal('iglesia_compania_jesus')],
    contenidoAr: ContenidoAr(
      titulo: 'Iglesia de la Compañía de Jesús',
      datosClave: [
        'Obra de los jesuitas',
        'Barroco quiteño',
        'Interior decorado con pan de oro',
      ],
    ),
    textoNarracion:
        'Te encuentras ante la Iglesia de la Compañía de Jesús, en el Centro '
        'Histórico de Quito. Fue construida por la orden jesuita durante el '
        'periodo colonial, entre los siglos XVII y XVIII, y es una de las '
        'obras más representativas del barroco quiteño. Su interior destaca '
        'por la abundante decoración dorada.',
    etiquetaModelo: 'iglesia_compania_jesus',
    idioma: 'es',
    activo: true,
    version: 1,
    fechaActualizacionUtc: kFechaSemillaUtc,
  ),
  AtractivoTuristico(
    id: 'monumento_independencia',
    nombre: 'Monumento a la Independencia (Plaza Grande)',
    descripcionHistorica:
        'Monumento ubicado en la Plaza de la Independencia, conocida como '
        'Plaza Grande, en el corazón del Centro Histórico de Quito. '
        'Recuerda el Primer Grito de Independencia del 10 de agosto de 1809 '
        'y está coronado por una figura alegórica de la Libertad.',
    descripcionCultural:
        'La plaza es un espacio de encuentro cívico y político de la '
        'ciudad. A su alrededor se encuentran edificios emblemáticos como el '
        'Palacio de Carondelet, la Catedral Metropolitana y el Palacio '
        'Arzobispal.',
    categoria: CategoriaAtractivo.monumento,
    ubicacion: const Coordenada(latitud: -0.2201, longitud: -78.5121),
    direccion: 'Plaza Grande, Centro Histórico de Quito',
    imagenes: [_imagenPrincipal('monumento_independencia')],
    contenidoAr: ContenidoAr(
      titulo: 'Monumento a la Independencia',
      datosClave: [
        'Plaza Grande, Centro Histórico',
        'Recuerda el Primer Grito de Independencia (1809)',
        'Rodeado por edificios históricos',
      ],
    ),
    textoNarracion:
        'Estás en la Plaza Grande, frente al Monumento a la Independencia. '
        'Este monumento recuerda el Primer Grito de Independencia del 10 de '
        'agosto de 1809. La plaza es el centro cívico del Centro Histórico y '
        'está rodeada por edificios emblemáticos como el Palacio de '
        'Carondelet y la Catedral Metropolitana.',
    etiquetaModelo: 'monumento_independencia',
    idioma: 'es',
    activo: true,
    version: 1,
    fechaActualizacionUtc: kFechaSemillaUtc,
  ),
  AtractivoTuristico(
    id: 'virgen_panecillo',
    nombre: 'Virgen del Panecillo',
    descripcionHistorica:
        'Escultura monumental de la Virgen sobre la colina del Panecillo, '
        'que domina el Centro Histórico de Quito. Está inspirada en la '
        'imagen de la Virgen de Quito, obra atribuida al escultor Bernardo '
        'de Legarda en el siglo XVIII, y está construida con piezas de '
        'aluminio.',
    descripcionCultural:
        'Es uno de los símbolos más reconocibles de Quito y una referencia '
        'visual desde numerosos puntos de la ciudad. Desde la colina se '
        'obtiene una vista panorámica del casco colonial y de los '
        'alrededores.',
    categoria: CategoriaAtractivo.monumento,
    ubicacion: const Coordenada(latitud: -0.2289, longitud: -78.5186),
    direccion: 'Colina del Panecillo, Quito',
    imagenes: [_imagenPrincipal('virgen_panecillo')],
    contenidoAr: ContenidoAr(
      titulo: 'Virgen del Panecillo',
      datosClave: [
        'Escultura de aluminio sobre la colina del Panecillo',
        'Inspirada en la Virgen de Quito de Legarda',
        'Mirador sobre el Centro Histórico',
      ],
    ),
    textoNarracion:
        'Estás frente a la Virgen del Panecillo, una escultura monumental '
        'que se alza sobre la colina del mismo nombre y domina el Centro '
        'Histórico de Quito. Está inspirada en la imagen de la Virgen de '
        'Quito, del escultor Bernardo de Legarda, y fue construida con '
        'piezas de aluminio. Desde la colina se obtiene una vista '
        'panorámica de la ciudad.',
    etiquetaModelo: 'virgen_panecillo',
    idioma: 'es',
    activo: true,
    version: 1,
    fechaActualizacionUtc: kFechaSemillaUtc,
  ),
  AtractivoTuristico(
    id: 'mitad_del_mundo',
    nombre: 'Monumento a la Mitad del Mundo',
    descripcionHistorica:
        'Monumento ubicado al norte de Quito, en San Antonio de Pichincha, '
        'que marca la latitud cero del planeta y da nombre al país. Rinde '
        'homenaje a las misiones geodésicas del siglo XVIII que midieron el '
        'arco de meridiano en la región.',
    descripcionCultural:
        'Es uno de los destinos turísticos más visitados cerca de Quito. '
        'Las mediciones modernas con GPS sitúan la línea ecuatorial real a '
        'poca distancia del monumento, un dato que suele despertar la '
        'curiosidad de los visitantes.',
    categoria: CategoriaAtractivo.monumento,
    ubicacion: const Coordenada(latitud: -0.0022, longitud: -78.4558),
    direccion: 'San Antonio de Pichincha, Quito',
    imagenes: [_imagenPrincipal('mitad_del_mundo')],
    contenidoAr: ContenidoAr(
      titulo: 'Mitad del Mundo',
      datosClave: [
        'Marca la latitud 0° en San Antonio de Pichincha',
        'Recuerda las misiones geodésicas del siglo XVIII',
        'A unos 24 km al norte del Centro Histórico',
      ],
    ),
    textoNarracion:
        'Bienvenido al Monumento a la Mitad del Mundo, en San Antonio de '
        'Pichincha, al norte de Quito. Marca la latitud cero y recuerda las '
        'misiones geodésicas del siglo XVIII que midieron el arco de '
        'meridiano en esta región. Por eso el país lleva el nombre de '
        'Ecuador.',
    etiquetaModelo: 'mitad_del_mundo',
    idioma: 'es',
    activo: true,
    version: 1,
    fechaActualizacionUtc: kFechaSemillaUtc,
  ),
];
