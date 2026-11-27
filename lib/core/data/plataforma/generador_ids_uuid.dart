import 'package:smart_tourism_ar/core/domain/puertos/generador_ids.dart';
import 'package:uuid/uuid.dart';

/// Generador de identificadores UUID v4.
final class GeneradorIdsUuid implements GeneradorIds {
  GeneradorIdsUuid([Uuid? uuid]) : _uuid = uuid ?? const Uuid();

  final Uuid _uuid;

  @override
  String nuevo() => _uuid.v4();
}
