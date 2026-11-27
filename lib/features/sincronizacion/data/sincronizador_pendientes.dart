import 'dart:async';

import 'package:smart_tourism_ar/core/data/cola/cola_sincronizacion_local_datasource.dart';
import 'package:smart_tourism_ar/core/data/cola/entrada_cola_model.dart';
import 'package:smart_tourism_ar/core/domain/puertos/reloj.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/features/sincronizacion/data/datasources/remote/despachador_remoto.dart';
import 'package:smart_tourism_ar/features/sincronizacion/data/politica_reintentos.dart';

/// Resultado de procesar una entrada de la cola.
/// `continuar`: la entrada quedó reprogramada o fallida y se sigue con la
/// siguiente; `detener`: falta de red, se corta la pasada.
enum _Paso { enviada, continuar, detener }

/// Procesa la cola en orden de creación con reintentos acotados (plan 5.2,
/// docs/02 sección 4). Un solo proceso a la vez: una llamada concurrente no
/// espera (evita un interbloqueo si el despachador vuelve a llamar); solo
/// marca "volver a ejecutar" con el usuario más reciente solicitado.
///
/// Un envío en vuelo puede terminar después de que la sesión se cierre (el
/// tope de `CerrarSesion` no lo cancela): el despachador debe ser idempotente.
final class SincronizadorPendientes {
  SincronizadorPendientes(
    this._cola,
    this._despachador,
    this._politica,
    this._reloj,
  );

  final ColaSincronizacionLocalDataSource _cola;
  final DespachadorRemoto _despachador;
  final PoliticaReintentos _politica;
  final Reloj _reloj;
  bool _ejecutando = false;
  bool _repetir = false;
  bool _recuperado = false;
  String? _usuarioSiguiente;
  Completer<void>? _fin;

  /// Recuperación explícita: lo que quedó `en_proceso` vuelve a `pendiente`.
  /// Opcional: la primera pasada de [sincronizar] ya lo hace una vez.
  Future<void> iniciar() async {
    await _cola.recuperarEnProceso();
    _recuperado = true;
  }

  /// Completa cuando termina la ejecución en curso (ya hecho si no hay ninguna).
  Future<void> esperarFin() => _fin?.future ?? Future<void>.value();

  /// Envía lo vencido y devuelve el número de operaciones enviadas.
  Future<int> sincronizar(String usuarioId) async {
    if (_ejecutando) {
      _repetir = true;
      _usuarioSiguiente = usuarioId;
      return 0;
    }
    _ejecutando = true;
    final fin = _fin = Completer<void>();
    try {
      return await _ejecutar(usuarioId);
    } finally {
      _ejecutando = false;
      _fin = null;
      fin.complete();
    }
  }

  Future<int> _ejecutar(String usuarioId) async {
    if (!_recuperado) await iniciar();
    var usuario = usuarioId;
    var enviadas = 0;
    do {
      _repetir = false;
      enviadas += await _procesarVencidas(usuario);
      usuario = _usuarioSiguiente ?? usuario;
      _usuarioSiguiente = null;
    } while (_repetir);
    return enviadas;
  }

  Future<int> _procesarVencidas(String usuarioId) async {
    final corte = _reloj.ahoraUtc();
    var enviadas = 0;
    while (true) {
      final entrada = await _cola.reclamarSiguiente(usuarioId, corte);
      if (entrada == null) return enviadas;
      final paso = await _procesar(entrada);
      if (paso == _Paso.detener) return enviadas;
      if (paso == _Paso.enviada) enviadas++;
    }
  }

  Future<_Paso> _procesar(EntradaColaModel entrada) async {
    final respuesta = await _enviar(entrada);
    switch (respuesta) {
      case Exito():
        await _cola.completar(entrada.id!);
        return _Paso.enviada;
      case Fallo(:final failure):
        return _manejarFallo(entrada, failure);
    }
  }

  /// Una excepción del despachador es un fallo recuperable más: no debe dejar
  /// la entrada `en_proceso` ni cortar la pasada.
  Future<Resultado<void>> _enviar(EntradaColaModel entrada) async {
    try {
      return await _despachador.enviar(entrada);
    } on Object {
      return const Fallo(DesconocidoFailure());
    }
  }

  Future<_Paso> _manejarFallo(EntradaColaModel entrada, Failure failure) async {
    final mensaje = failure.mensaje;
    if (_politica.esFaltaDeRed(failure)) {
      await _reprogramar(entrada, entrada.intentos, mensaje);
      return _Paso.detener;
    }
    final intentos = entrada.intentos + 1;
    if (!_politica.esRecuperable(failure) || _politica.agotado(intentos)) {
      await _cola.marcarFallida(
        entrada.id!,
        intentos: intentos,
        error: mensaje,
      );
      return _Paso.continuar;
    }
    await _reprogramar(entrada, intentos, mensaje);
    return _Paso.continuar;
  }

  /// La espera cuenta desde el momento del fallo, no desde el inicio de la
  /// pasada (un envío lento no deja la entrada vencida de inmediato).
  Future<void> _reprogramar(
    EntradaColaModel entrada,
    int intentos,
    String error,
  ) {
    return _cola.reprogramar(
      entrada.id!,
      intentos: intentos,
      proximoIntentoUtc: _reloj.ahoraUtc().add(
        _politica.espera(entrada.intentos),
      ),
      error: error,
    );
  }
}
