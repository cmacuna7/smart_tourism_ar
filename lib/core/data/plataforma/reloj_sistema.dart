import 'package:smart_tourism_ar/core/domain/puertos/reloj.dart';

/// Reloj real del dispositivo, siempre en UTC.
final class RelojSistema implements Reloj {
  const RelojSistema();

  @override
  DateTime ahoraUtc() => DateTime.now().toUtc();
}
