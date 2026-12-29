import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/core/theme/tema_app.dart';
import 'package:smart_tourism_ar/features/auth/domain/entities/usuario.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/auth_dependencias.dart';

import 'mocks.dart';

/// Entorno de pruebas de la UI de autenticación: un `AuthRepository` simulado
/// con la sesión controlada por [emitir]. No usa Firebase.
class EntornoAuthFake {
  EntornoAuthFake({Usuario? usuarioActual}) {
    when(() => repo.usuarioActual).thenReturn(usuarioActual);
    when(repo.observarSesion).thenAnswer((_) => _sesion.stream);
    when(repo.cerrarSesion).thenAnswer((_) async => const Exito<void>(null));
  }

  final AuthRepositoryMock repo = AuthRepositoryMock();
  final StreamController<Usuario?> _sesion = StreamController.broadcast();

  /// Overrides que reemplazan el repositorio de autenticación.
  List<Override> get overrides => [
    authRepositoryProvider.overrideWithValue(repo),
  ];

  /// Emite un cambio de sesión (`null` = sin sesión).
  void emitir(Usuario? usuario) => _sesion.add(usuario);

  /// Hace fallar el stream de sesión (simula un error de la fuente).
  void fallarSesion() => _sesion.addError(Exception('fallo de la fuente'));

  Future<void> cerrar() => _sesion.close();
}

/// `MaterialApp` con el tema real y los [overrides] indicados.
Widget envolverEnApp(Widget home, {List<Override> overrides = const []}) {
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      theme: TemaApp.claro,
      darkTheme: TemaApp.oscuro,
      home: home,
    ),
  );
}
