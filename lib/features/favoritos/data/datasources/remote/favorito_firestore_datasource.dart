import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:smart_tourism_ar/core/data/cola/entrada_cola_model.dart';
import 'package:smart_tourism_ar/core/data/firebase/constantes_firebase.dart';
import 'package:smart_tourism_ar/core/data/firebase/ejecucion_firebase.dart';
import 'package:smart_tourism_ar/core/data/firebase/escritor_remoto_entidad.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/core/logging/registro.dart';
import 'package:smart_tourism_ar/features/favoritos/data/models/favorito_model.dart';
import 'package:smart_tourism_ar/features/favoritos/domain/entities/favorito.dart';

/// Se llama cuando el servidor tiene un favorito más reciente que la baja
/// local: la baja pierde y el estado local debe volver a reflejar el servidor.
/// [entradaId] es la entrada de cola que originó la baja: el alineamiento solo
/// procede si esa entrada sigue vigente (hallazgo H2).
typedef AlinearFavoritoLocal = Future<void> Function(
  Favorito remoto,
  int entradaId,
);

/// Envío de favoritos a `usuarios/{uid}/favoritos/{atractivoId}` con la regla
/// de "gana la última escritura" según `fechaUtc` (plan 5.2, hallazgo A-09).
///
/// Las reglas de Firestore aceptan crear un documento válido, reescribirlo
/// idéntico, reemplazarlo solo por uno con `fechaUtc` posterior y borrarlo.
/// Cada operación es una transacción con lectura previa:
/// - `crear`: se escribe si el documento no existe o si su fecha es anterior
///   a la del alta (un alta más nueva reemplaza a la antigua, H1); si la
///   remota es igual o posterior no se escribe (idempotente).
/// - `eliminar`: si no existe, nada que hacer; si existe y su `fechaUtc` es
///   posterior a la de la baja, la baja pierde (se alinea lo local); si no, se
///   borra.
///
/// Es idempotente: repetir cualquiera de las dos operaciones no cambia el
/// resultado. No toca SQLite salvo por el callback [_alinear], que se invoca
/// fuera de la transacción de Firestore; si falla, se devuelve un fallo
/// recuperable para que la baja se reintente (y se vuelva a alinear).
final class FavoritoFirestoreDataSource implements EscritorRemotoEntidad {
  const FavoritoFirestoreDataSource(this._firestore, [this._alinear]);

  final FirebaseFirestore _firestore;
  final AlinearFavoritoLocal? _alinear;

  @override
  Future<Resultado<void>> enviar(EntradaColaModel entrada) async {
    final Favorito favorito;
    try {
      favorito = FavoritoModel.dePayload(
        entrada.payload,
        usuarioId: entrada.usuarioId,
        atractivoId: entrada.entidadId,
      );
    } on Object {
      return const Fallo(DatosInvalidosFailure());
    }
    final resultado = await ejecutarTransaccion(
      _firestore,
      (tx, vigente) =>
          _aplicar(tx, vigente, _referencia(favorito), favorito, entrada),
    );
    return _alinearSiPerdio(resultado, entrada.id);
  }

  DocumentReference<Map<String, dynamic>> _referencia(Favorito f) => _firestore
      .collection(ColeccionesFirestore.usuarios)
      .doc(f.usuarioId)
      .collection(ColeccionesFirestore.favoritos)
      .doc(f.atractivoId);

  /// Devuelve el favorito remoto ganador si la baja perdió; `null` si no.
  Future<Favorito?> _aplicar(
    Transaction tx,
    void Function() vigente,
    DocumentReference<Map<String, dynamic>> ref,
    Favorito favorito,
    EntradaColaModel entrada,
  ) async {
    final actual = await tx.get(ref);
    vigente();
    return switch (entrada.operacion) {
      OperacionSync.crear => _crear(tx, ref, favorito, actual),
      OperacionSync.eliminar => _eliminar(tx, ref, favorito, actual),
    };
  }

  Favorito? _crear(
    Transaction tx,
    DocumentReference<Map<String, dynamic>> ref,
    Favorito favorito,
    DocumentSnapshot<Map<String, dynamic>> actual,
  ) {
    final datos = actual.data();
    final remota = !actual.exists || datos == null
        ? null
        : FavoritoModel.fechaDeDocumento(datos);
    if (remota == null || remota.isBefore(favorito.fechaUtc)) {
      tx.set(ref, FavoritoModel.aDocumento(favorito));
    }
    return null;
  }

  Favorito? _eliminar(
    Transaction tx,
    DocumentReference<Map<String, dynamic>> ref,
    Favorito baja,
    DocumentSnapshot<Map<String, dynamic>> actual,
  ) {
    final datos = actual.data();
    if (!actual.exists || datos == null) return null;
    final fechaRemota = FavoritoModel.fechaDeDocumento(datos);
    if (fechaRemota.isAfter(baja.fechaUtc)) {
      return Favorito(
        usuarioId: baja.usuarioId,
        atractivoId: baja.atractivoId,
        fechaUtc: fechaRemota,
      );
    }
    tx.delete(ref);
    return null;
  }

  Future<Resultado<void>> _alinearSiPerdio(
    Resultado<Favorito?> resultado,
    int? entradaId,
  ) async {
    switch (resultado) {
      case Fallo(:final failure):
        return Fallo(failure);
      case Exito(valor: final remoto?) when entradaId != null:
        return _alinearLocal(remoto, entradaId);
      case Exito():
        return const Exito(null);
    }
  }

  /// Un fallo local no se silencia: la baja ya perdió en el servidor, pero el
  /// estado local sigue sin reflejarlo. Se devuelve un fallo recuperable y la
  /// entrada se reintenta (la transacción vuelve a dar el mismo resultado).
  Future<Resultado<void>> _alinearLocal(Favorito remoto, int entradaId) async {
    try {
      await _alinear?.call(remoto, entradaId);
      return const Exito(null);
    } on Object catch (error) {
      Registro.aviso(
        'favoritos.alineacion_local_fallida',
        campos: {'tipo': error.runtimeType.toString()},
      );
      return const Fallo(DesconocidoFailure());
    }
  }
}
