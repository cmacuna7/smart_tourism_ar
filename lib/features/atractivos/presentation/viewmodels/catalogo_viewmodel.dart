import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/core/utils/ejecutar_seguro.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/value_objects/filtro_catalogo.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/viewmodels/atractivos_dependencias.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/viewmodels/estado_catalogo.dart';

/// ViewModel del catálogo (RF-02). Offline-first: muestra de inmediato lo que
/// hay en SQLite y refresca en segundo plano desde Firestore; si el refresco
/// falla, conserva la caché y avisa. El dominio ya excluye los inactivos.
final catalogoViewModelProvider =
    NotifierProvider.autoDispose<CatalogoViewModel, EstadoCatalogo>(
      CatalogoViewModel.new,
    );

class CatalogoViewModel extends Notifier<EstadoCatalogo> {
  String _texto = '';
  AvisoCatalogo? _aviso;

  /// Refresco remoto en curso: las llamadas solapadas (inicial, pull-to-refresh,
  /// "Reintentar") comparten una sola ejecución y un único aviso final.
  Future<void>? _refrescoEnCurso;

  /// Descarta respuestas de lecturas antiguas (búsquedas que se solapan).
  int _secuencia = 0;

  @override
  EstadoCatalogo build() {
    unawaited(Future.microtask(_cargarYRefrescar));
    return const CatalogoCargando();
  }

  Future<void> _cargarYRefrescar() async {
    await _cargar();
    if (ref.mounted) await refrescar();
  }

  /// Reintenta tras un error de lectura local.
  Future<void> reintentar() async {
    state = const CatalogoCargando();
    await _cargarYRefrescar();
  }

  /// Filtra por nombre (sin distinguir mayúsculas ni tildes).
  Future<void> buscar(String texto) {
    _texto = texto;
    return _cargar();
  }

  /// Refresca desde el servidor y vuelve a leer la caché. Sirve también para
  /// el pull-to-refresh y el botón "Reintentar" del catálogo vacío.
  Future<void> refrescar() => _refrescoEnCurso ??= _refrescar().whenComplete(
    () => _refrescoEnCurso = null,
  );

  Future<void> _refrescar() async {
    final resultado = await ejecutarSeguro(
      () => ref.read(refrescarCatalogoProvider)(),
      'catalogo.refrescar_excepcion',
    );
    if (!ref.mounted) return;
    _aviso = _avisoDe(resultado);
    await _cargar();
  }

  AvisoCatalogo? _avisoDe(Resultado<Object?> resultado) {
    return switch (resultado) {
      Exito() => null,
      Fallo(:final failure) when failure is SinConexionFailure =>
        AvisoCatalogo.sinConexion,
      Fallo() => AvisoCatalogo.noActualizado,
    };
  }

  Future<void> _cargar() async {
    final secuencia = ++_secuencia;
    final resultado = await _leerLocal();
    if (!ref.mounted || secuencia != _secuencia) return;
    state = resultado.when(
      exito: (lista) =>
          CatalogoListo(atractivos: lista, texto: _texto, aviso: _aviso),
      fallo: (_) => const CatalogoConError(),
    );
  }

  Future<Resultado<List<AtractivoTuristico>>> _leerLocal() {
    final texto = _texto.trim();
    return ejecutarSeguro(
      () => ref.read(obtenerCatalogoProvider)(
        filtro: FiltroCatalogo(texto: texto.isEmpty ? null : texto),
      ),
      'catalogo.leer_excepcion',
    );
  }
}
