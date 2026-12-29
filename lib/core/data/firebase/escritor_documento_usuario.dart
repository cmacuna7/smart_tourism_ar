import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:smart_tourism_ar/core/data/cola/entrada_cola_model.dart';
import 'package:smart_tourism_ar/core/data/firebase/constantes_firebase.dart';
import 'package:smart_tourism_ar/core/data/firebase/ejecucion_firebase.dart';
import 'package:smart_tourism_ar/core/data/firebase/escritor_remoto_entidad.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';

/// Convierte el payload JSON de la cola en los campos del documento de
/// Firestore. Lanza `FormatException` si el payload no es válido.
typedef ConvertidorPayload = Map<String, Object?> Function(
  String payload, {
  required String usuarioId,
});

/// Escritura idempotente de un documento `usuarios/{uid}/<coleccion>/{id}`
/// cuyo id lo define el cliente (visitas y reconocimientos, plan 5.2):
/// - `crear`: `set` con id fijo y payload determinista. Un reintento reescribe
///   los mismos datos y las reglas lo aceptan (`sinCambios()`).
/// - `eliminar`: `delete`, inocuo si el documento no existe.
///
/// Un payload inválido es `DatosInvalidosFailure` (no recuperable): no mejora
/// al reintentar.
base class EscritorDocumentoUsuario implements EscritorRemotoEntidad {
  const EscritorDocumentoUsuario(
    this._firestore, {
    required this._coleccion,
    required this._convertir,
  });

  final FirebaseFirestore _firestore;
  final String _coleccion;
  final ConvertidorPayload _convertir;

  @override
  Future<Resultado<void>> enviar(EntradaColaModel entrada) async {
    return switch (entrada.operacion) {
      OperacionSync.crear => _crear(entrada),
      OperacionSync.eliminar => ejecutarFirebase(
        () => _referencia(entrada).delete(),
      ),
    };
  }

  // La referencia se arma dentro de la llamada protegida: cualquier excepción
  // de la librería debe llegar como `Failure`, no escapar.
  DocumentReference<Map<String, dynamic>> _referencia(
    EntradaColaModel entrada,
  ) => _firestore
      .collection(ColeccionesFirestore.usuarios)
      .doc(entrada.usuarioId)
      .collection(_coleccion)
      .doc(entrada.entidadId);

  Future<Resultado<void>> _crear(EntradaColaModel entrada) async {
    final Map<String, Object?> datos;
    try {
      datos = _convertir(entrada.payload, usuarioId: entrada.usuarioId);
    } on Object {
      return const Fallo(DatosInvalidosFailure());
    }
    return ejecutarFirebase(() => _referencia(entrada).set(datos));
  }
}
