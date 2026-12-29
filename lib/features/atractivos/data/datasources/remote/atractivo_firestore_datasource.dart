import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:smart_tourism_ar/core/data/firebase/constantes_firebase.dart';
import 'package:smart_tourism_ar/core/data/firebase/conversiones_firestore.dart';
import 'package:smart_tourism_ar/core/data/firebase/ejecucion_firebase.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/core/logging/registro.dart';
import 'package:smart_tourism_ar/features/atractivos/data/datasources/remote/atractivo_remote_datasource.dart';
import 'package:smart_tourism_ar/features/atractivos/data/models/atractivo_firestore_model.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';

/// Campo del cursor incremental (docs/03, sección 3.1).
const String _campoFecha = 'fechaActualizacionUtc';

/// Tope de páginas leídas para completar un lote cuando hay documentos
/// inválidos que omitir: evita un bucle si la colección está llena de basura.
const int kMaxPaginasPorLote = 5;

enum _EfectoEscritura { escrito, conflicto }

/// Catálogo en Firestore (`atractivos/{id}`): lectura incremental con cursor
/// compuesto `(fechaActualizacionUtc, id)` y escritura de administrador con
/// control optimista por `version` (las reglas son la última barrera).
final class AtractivoFirestoreDataSource implements AtractivoRemoteDataSource {
  const AtractivoFirestoreDataSource(this._firestore, this._uidActual);

  final FirebaseFirestore _firestore;

  /// uid del administrador autenticado (auditoría `actualizadoPor`).
  final String? Function() _uidActual;

  CollectionReference<Map<String, dynamic>> get _coleccion =>
      _firestore.collection(ColeccionesFirestore.atractivos);

  @override
  Future<Resultado<List<AtractivoTuristico>>> obtenerLote({
    DateTime? desdeUtc,
    CursorCatalogo? despuesDe,
    int limite = kTamanoLoteCatalogo,
  }) => ejecutarFirebase(() => _leerValidos(desdeUtc, despuesDe, limite));

  /// Lee páginas hasta reunir [limite] documentos válidos o agotar la
  /// colección, omitiendo (y registrando sin datos) los inválidos (N5).
  Future<List<AtractivoTuristico>> _leerValidos(
    DateTime? desdeUtc,
    CursorCatalogo? despuesDe,
    int limite,
  ) async {
    final validos = <AtractivoTuristico>[];
    var ancla = despuesDe == null ? null : await _ancla(despuesDe);
    // Sin un ancla válida (no existe o cambió de fecha) se relee desde la
    // fecha del cursor: los duplicados son inocuos por el upsert según `version`.
    final desde = despuesDe != null && ancla == null
        ? _maxima(desdeUtc, despuesDe.fechaUtc)
        : desdeUtc;
    for (var pagina = 0; pagina < kMaxPaginasPorLote; pagina++) {
      final pedidos = limite - validos.length;
      final docs = (await _consulta(desde, ancla, pedidos).get(soloServidor))
          .docs;
      for (final doc in docs) {
        _agregarSiValido(doc, validos);
      }
      final agotado = docs.length < pedidos;
      if (agotado || validos.length >= limite) break;
      ancla = docs.last;
    }
    return validos;
  }

  DateTime _maxima(DateTime? a, DateTime b) =>
      a != null && a.isAfter(b) ? a : b;

  /// El ancla solo vale si su fecha actual coincide con la del cursor (a
  /// milisegundos, la precisión que guarda el cliente): si otro administrador
  /// la modificó entre dos lotes, `startAfterDocument` saltaría documentos y
  /// se usa el respaldo por fecha (H8).
  Future<DocumentSnapshot<Map<String, dynamic>>?> _ancla(
    CursorCatalogo cursor,
  ) async {
    final doc = await _coleccion.doc(cursor.id).get(soloServidor);
    final fecha = doc.data()?[_campoFecha];
    final coincide =
        fecha is Timestamp &&
        fecha.millisecondsSinceEpoch == cursor.fechaUtc.millisecondsSinceEpoch;
    return doc.exists && coincide ? doc : null;
  }

  /// Orden `(fechaActualizacionUtc, id)`: `startAfterDocument` sitúa el cursor
  /// en esa pareja exacta, así que los documentos con la misma fecha (un lote
  /// de siembra comparte `request.time`) no se pierden ni se repiten (N4).
  /// El desempate por id (`FieldPath.documentId`, ascendente) no necesita un
  /// índice compuesto.
  Query<Map<String, dynamic>> _consulta(
    DateTime? desdeUtc,
    DocumentSnapshot<Map<String, dynamic>>? ancla,
    int limite,
  ) {
    var consulta = _coleccion
        .orderBy(_campoFecha)
        .orderBy(FieldPath.documentId);
    if (desdeUtc != null) {
      consulta = consulta.where(
        _campoFecha,
        isGreaterThanOrEqualTo: aTimestamp(desdeUtc),
      );
    }
    if (ancla != null) consulta = consulta.startAfterDocument(ancla);
    return consulta.limit(limite);
  }

  void _agregarSiValido(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
    List<AtractivoTuristico> destino,
  ) {
    try {
      destino.add(AtractivoFirestoreModel.deDocumento(doc.id, doc.data()));
    } on Object catch (error) {
      // Sin datos del documento: solo su id público (slug) y el tipo de fallo.
      Registro.aviso(
        'catalogo.documento_invalido_omitido',
        campos: {'id': doc.id, 'tipo': error.runtimeType.toString()},
      );
    }
  }

  @override
  Future<Resultado<AtractivoTuristico>> guardar(AtractivoTuristico atractivo) {
    final uid = _uidActual();
    if (uid == null) return Future.value(const Fallo(NoAutorizadoFailure()));
    return _escribir(
      atractivo.id,
      (actual) => _versionParaGuardar(actual, atractivo.version),
      (version) => AtractivoFirestoreModel.aDocumento(
        atractivo,
        version: version,
        actualizadoPor: uid,
      ),
    );
  }

  @override
  Future<Resultado<AtractivoTuristico>> desactivar({
    required String id,
    required int versionEsperada,
  }) async {
    final uid = _uidActual();
    if (uid == null) return const Fallo(NoAutorizadoFailure());
    final actual = await ejecutarFirebase(
      () => _coleccion.doc(id).get(soloServidor),
    );
    switch (actual) {
      case Fallo(:final failure):
        return Fallo(failure);
      case Exito(:final valor) when !valor.exists:
        return const Fallo(NoEncontradoFailure());
      case Exito(:final valor):
        return _escribir(
          id,
          (existente) => existente != null && existente == versionEsperada
              ? existente + 1
              : null,
          (version) => _documentoInactivo(valor, version, uid),
        );
    }
  }

  Map<String, Object?> _documentoInactivo(
    DocumentSnapshot<Map<String, dynamic>> base,
    int version,
    String uid,
  ) {
    final entidad = AtractivoFirestoreModel.deDocumento(base.id, base.data()!);
    return AtractivoFirestoreModel.aDocumento(
      AtractivoTuristico(
        id: entidad.id,
        nombre: entidad.nombre,
        descripcionHistorica: entidad.descripcionHistorica,
        descripcionCultural: entidad.descripcionCultural,
        categoria: entidad.categoria,
        ubicacion: entidad.ubicacion,
        direccion: entidad.direccion,
        imagenes: entidad.imagenes,
        contenidoAr: entidad.contenidoAr,
        textoNarracion: entidad.textoNarracion,
        etiquetaModelo: entidad.etiquetaModelo,
        idioma: entidad.idioma,
        activo: false,
        version: version,
        fechaActualizacionUtc: entidad.fechaActualizacionUtc,
      ),
      version: version,
      actualizadoPor: uid,
    );
  }

  /// Versión a escribir: `null` si la versión conocida por el cliente no
  /// coincide con la del servidor. Documento nuevo: solo con `version == 1`.
  int? _versionParaGuardar(int? remota, int conocida) {
    if (remota == null) return conocida == 1 ? 1 : null;
    return remota == conocida ? remota + 1 : null;
  }

  /// Transacción con lectura de la versión remota (control optimista) y
  /// relectura del documento confirmado (con la fecha del servidor).
  Future<Resultado<AtractivoTuristico>> _escribir(
    String id,
    int? Function(int? versionRemota) siguienteVersion,
    Map<String, Object?> Function(int version) documento,
  ) async {
    final ref = _coleccion.doc(id);
    final efecto = await ejecutarTransaccion(_firestore, (tx, vigente) async {
      final actual = await tx.get(ref);
      vigente();
      final remota = actual.exists
          ? (actual.data()!['version'] as num?)?.toInt()
          : null;
      final version = siguienteVersion(remota);
      if (version == null) return _EfectoEscritura.conflicto;
      tx.set(ref, documento(version));
      return _EfectoEscritura.escrito;
    });
    switch (efecto) {
      case Fallo(:final failure):
        return Fallo(failure);
      case Exito(valor: _EfectoEscritura.conflicto):
        return const Fallo(ConflictoFailure());
      case Exito():
        return ejecutarFirebase(() async {
          final confirmado = await ref.get(soloServidor);
          return AtractivoFirestoreModel.deDocumento(id, confirmado.data()!);
        });
    }
  }
}
