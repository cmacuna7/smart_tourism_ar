import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

/// Transacción cuya lectura tarda [demora] y que registra las escrituras.
final class TransaccionLenta extends Fake implements Transaction {
  TransaccionLenta(this.demora);

  final Duration demora;
  final List<String> escrituras = [];

  @override
  Future<DocumentSnapshot<T>> get<T extends Object?>(
    DocumentReference<T> documento,
  ) async {
    await Future<void>.delayed(demora);
    final instantanea = await FakeFirebaseFirestore().doc('x/y').get();
    return instantanea as DocumentSnapshot<T>;
  }

  @override
  Transaction set<T>(
    DocumentReference<T> documento,
    T datos, [
    SetOptions? opciones,
  ]) {
    escrituras.add('set');
    return this;
  }

  @override
  Transaction delete(DocumentReference<dynamic> documento) {
    escrituras.add('delete');
    return this;
  }
}

/// Firestore que ejecuta el manejador de la transacción sin imponer timeout
/// propio (como el SDK real, que no se detiene cuando vence el de Dart).
final class FirestoreLento extends Fake implements FirebaseFirestore {
  FirestoreLento(this.transaccion);

  final Transaction transaccion;

  @override
  CollectionReference<Map<String, dynamic>> collection(String ruta) =>
      FakeFirebaseFirestore().collection(ruta);

  @override
  Future<T> runTransaction<T>(
    TransactionHandler<T> manejador, {
    Duration timeout = const Duration(seconds: 30),
    int maxAttempts = 5,
  }) => manejador(transaccion);
}
