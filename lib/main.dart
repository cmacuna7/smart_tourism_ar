import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_tourism_ar/app/app.dart';
import 'package:smart_tourism_ar/app/di/arranque.dart';
import 'package:smart_tourism_ar/app/pages/error_arranque_page.dart';
import 'package:smart_tourism_ar/core/logging/registro.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _registrarCapturaGlobal();
  switch (await prepararArranque()) {
    case ArranqueListo(:final contenedor):
      runApp(
        UncontrolledProviderScope(
          container: contenedor,
          child: const SmartTourismApp(),
        ),
      );
    case ArranqueFallido():
      runApp(const ErrorArranqueApp());
  }
}

/// Captura global en modo de fallo seguro (plan 6.2): se registra el tipo de
/// la excepción, nunca su mensaje ni datos del usuario.
void _registrarCapturaGlobal() {
  FlutterError.onError = (detalles) => Registro.error(
    'flutter.error',
    campos: {'tipo': detalles.exception.runtimeType.toString()},
  );
  PlatformDispatcher.instance.onError = (error, pila) {
    Registro.error(
      'plataforma.error',
      campos: {'tipo': error.runtimeType.toString()},
    );
    return true;
  };
}
