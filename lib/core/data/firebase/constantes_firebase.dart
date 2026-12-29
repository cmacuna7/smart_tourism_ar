import 'package:cloud_firestore/cloud_firestore.dart';

/// Tiempo máximo de cada llamada de red a Firebase (plan 5.2; CLAUDE.md:
/// timeouts explícitos).
const Duration kTimeoutFirebase = Duration(seconds: 10);

/// Intentos de una transacción ante contención (el valor por defecto es 5).
const int kIntentosTransaccion = 3;

/// Colecciones de Firestore (docs/03, sección 3.1).
abstract final class ColeccionesFirestore {
  static const String usuarios = 'usuarios';
  static const String atractivos = 'atractivos';
  static const String visitas = 'visitas';
  static const String favoritos = 'favoritos';
  static const String reconocimientos = 'reconocimientos';
}

/// Lecturas que no deben aceptar la caché local como éxito (H9): un wifi sin
/// salida devolvería una caché vacía como si fuera la respuesta del servidor.
/// Con `Source.server` falla y el repositorio degrada a SQLite.
const GetOptions soloServidor = GetOptions(source: Source.server);
