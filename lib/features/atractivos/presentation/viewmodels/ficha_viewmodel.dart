import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/utils/ejecutar_seguro.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/viewmodels/atractivos_dependencias.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/viewmodels/estado_ficha.dart';

/// ViewModel de la ficha de un atractivo (RF-02). Lee de SQLite, así que
/// funciona sin conexión (RNF-07). Un id mal formado, inexistente o inactivo
/// es "no encontrada".
final fichaViewModelProvider = NotifierProvider.autoDispose
    .family<FichaViewModel, EstadoFicha, String>(FichaViewModel.new);

class FichaViewModel extends Notifier<EstadoFicha> {
  FichaViewModel(this.id);

  final String id;

  @override
  EstadoFicha build() {
    if (!patronIdAtractivo.hasMatch(id)) return const FichaNoEncontrada();
    unawaited(Future.microtask(_cargar));
    return const FichaCargando();
  }

  /// Vuelve a leer la ficha (botón "Reintentar").
  Future<void> reintentar() {
    state = const FichaCargando();
    return _cargar();
  }

  Future<void> _cargar() async {
    final resultado = await ejecutarSeguro(
      () => ref.read(obtenerAtractivoProvider)(id),
      'ficha.leer_excepcion',
    );
    if (!ref.mounted) return;
    state = resultado.when(
      exito: (atractivo) =>
          atractivo.activo ? FichaLista(atractivo) : const FichaNoEncontrada(),
      fallo: (f) => f is NoEncontradoFailure
          ? const FichaNoEncontrada()
          : const FichaConError(),
    );
  }
}
