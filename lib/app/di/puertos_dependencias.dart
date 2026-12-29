import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_tourism_ar/core/domain/puertos/generador_ids.dart';
import 'package:smart_tourism_ar/core/domain/puertos/monitor_conectividad.dart';
import 'package:smart_tourism_ar/core/domain/puertos/reloj.dart';

const String _sinImplementacion = 'Se sobrescribe en app/di';

/// Puertos transversales (docs/03, 6.8) como providers de contrato sin
/// implementación: `overrides_produccion.dart` los sustituye y las pruebas
/// pueden usar fakes. Los providers de cada feature los consumen desde aquí.
final relojProvider = Provider<Reloj>(
  (ref) => throw UnimplementedError(_sinImplementacion),
);

final generadorIdsProvider = Provider<GeneradorIds>(
  (ref) => throw UnimplementedError(_sinImplementacion),
);

final monitorConectividadProvider = Provider<MonitorConectividad>(
  (ref) => throw UnimplementedError(_sinImplementacion),
);
