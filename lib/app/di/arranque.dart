import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_tourism_ar/app/di/disparador_dependencias.dart';
import 'package:smart_tourism_ar/app/di/observador_ciclo_vida.dart';
import 'package:smart_tourism_ar/app/di/overrides_produccion.dart';
import 'package:smart_tourism_ar/app/di/proveedores_infraestructura.dart';
import 'package:smart_tourism_ar/core/data/bd/base_datos_app.dart';
import 'package:smart_tourism_ar/core/logging/registro.dart';
import 'package:smart_tourism_ar/features/atractivos/data/datasources/local/atractivo_local_datasource.dart';
import 'package:smart_tourism_ar/features/atractivos/data/semilla/precarga_semilla.dart';

/// Se activa con `--dart-define=USAR_EMULADORES=true` y solo en debug: dirige
/// Auth y Firestore a los emuladores locales (nunca al proyecto real).
const bool kUsarEmuladores = bool.fromEnvironment('USAR_EMULADORES');

/// Host de la máquina de desarrollo visto desde el emulador de Android. En un
/// dispositivo físico se usa `adb reverse` y `localhost`.
const String kHostEmuladores = '10.0.2.2';
const int kPuertoEmuladorFirestore = 8080;
const int kPuertoEmuladorAuth = 9099;

/// Resultado del arranque: contenedor listo o fallo controlado (sin detalles).
sealed class ResultadoArranque {
  const ResultadoArranque();
}

final class ArranqueListo extends ResultadoArranque {
  const ArranqueListo(this.contenedor);

  final ProviderContainer contenedor;
}

final class ArranqueFallido extends ResultadoArranque {
  const ArranqueFallido();
}

/// Sin reintento automático de providers (Riverpod 3): los repositorios ya
/// devuelven `Resultado` y gestionan sus propios reintentos (plan 6.1).
Duration? sinReintentos(int intentos, Object error) => null;

/// Inicializa Firebase, la base local y el contenedor de dependencias. Falla
/// de forma segura: ante cualquier error registra solo el tipo y devuelve
/// [ArranqueFallido] en lugar de dejar que la app se cierre con trazas.
Future<ResultadoArranque> prepararArranque() async {
  try {
    await Firebase.initializeApp();
    await configurarFirebase();
    final db = await const BaseDatosApp().abrirPorDefecto();
    await precargarSemillaSiVacio(
      AtractivoLocalDataSource(db),
      DateTime.now().toUtc(),
    );
    final contenedor = ProviderContainer(
      overrides: [
        baseDatosProvider.overrideWith((ref) {
          ref.onDispose(db.close);
          return db;
        }),
        ...crearOverridesProduccion(),
      ],
      retry: sinReintentos,
    );
    final disparador = contenedor.read(disparadorSincronizacionProvider)
      ..iniciar();
    WidgetsBinding.instance.addObserver(
      ObservadorCicloVida(
        alVolver: () => unawaited(disparador.reanudar()),
        alSalir: disparador.pausar,
      ),
    );
    return ArranqueListo(contenedor);
  } on Object catch (error) {
    Registro.error(
      'arranque.fallido',
      campos: {'tipo': error.runtimeType.toString()},
    );
    return const ArranqueFallido();
  }
}

/// Ajustes de Firebase que deben aplicarse antes del primer uso. La
/// persistencia de Firestore queda desactivada: el modo offline lo resuelve
/// SQLite y así no hay dos colas de escritura (plan 5.2, ADR 0006).
Future<void> configurarFirebase({
  FirebaseFirestore? firestore,
  FirebaseAuth? auth,
  bool usarEmuladores = kDebugMode && kUsarEmuladores,
}) async {
  final bd = firestore ?? FirebaseFirestore.instance;
  bd.settings = const Settings(persistenceEnabled: false);
  if (!usarEmuladores) return;
  bd.useFirestoreEmulator(kHostEmuladores, kPuertoEmuladorFirestore);
  await (auth ?? FirebaseAuth.instance).useAuthEmulator(
    kHostEmuladores,
    kPuertoEmuladorAuth,
  );
}
