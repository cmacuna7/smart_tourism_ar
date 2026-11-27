import 'dart:async';

import 'package:smart_tourism_ar/core/domain/puertos/monitor_conectividad.dart';

final class MonitorConectividadFake implements MonitorConectividad {
  MonitorConectividadFake({this._conectado = true});

  bool _conectado;
  final StreamController<bool> _controlador =
      StreamController<bool>.broadcast();

  @override
  Future<bool> get hayConexion async => _conectado;

  @override
  Stream<bool> observarConexion() => _controlador.stream;

  void cambiar({required bool conectado}) {
    _conectado = conectado;
    _controlador.add(conectado);
  }
}
