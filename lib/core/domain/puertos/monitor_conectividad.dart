/// Estado de la red. No garantiza acceso real a internet (docs/03, 6.8).
abstract class MonitorConectividad {
  Future<bool> get hayConexion;

  Stream<bool> observarConexion();
}
