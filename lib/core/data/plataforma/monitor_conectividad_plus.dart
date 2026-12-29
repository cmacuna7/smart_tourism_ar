import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:smart_tourism_ar/core/domain/puertos/monitor_conectividad.dart';

/// Estado de la red con `connectivity_plus`. Indica si hay un transporte de
/// red, no si hay acceso real a internet (docs/03, 6.8): las llamadas remotas
/// siguen devolviendo `SinConexionFailure` si fallan.
final class MonitorConectividadPlus implements MonitorConectividad {
  MonitorConectividadPlus([Connectivity? conectividad])
    : _conectividad = conectividad ?? Connectivity();

  final Connectivity _conectividad;

  @override
  Future<bool> get hayConexion async =>
      _hayRed(await _conectividad.checkConnectivity());

  @override
  Stream<bool> observarConexion() => _conectividad.onConnectivityChanged
      .distinct(_mismosTransportes)
      .map(_hayRed);

  /// Cambiar de wifi a datos móviles es una red nueva que puede tener salida
  /// aunque el estado "hay red" no cambie: se compara la lista, no el `bool`.
  bool _mismosTransportes(
    List<ConnectivityResult> a,
    List<ConnectivityResult> b,
  ) => a.length == b.length && a.toSet().containsAll(b);

  bool _hayRed(List<ConnectivityResult> resultados) =>
      resultados.any((r) => r != ConnectivityResult.none);
}
