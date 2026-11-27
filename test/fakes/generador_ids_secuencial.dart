import 'package:smart_tourism_ar/core/domain/puertos/generador_ids.dart';

/// Ids deterministas: `id-1`, `id-2`, ...
final class GeneradorIdsSecuencial implements GeneradorIds {
  GeneradorIdsSecuencial([this.prefijo = 'id']);

  final String prefijo;
  int _contador = 0;

  @override
  String nuevo() => '$prefijo-${++_contador}';
}
