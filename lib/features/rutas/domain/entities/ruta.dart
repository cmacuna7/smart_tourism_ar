import 'package:smart_tourism_ar/core/domain/value_objects/coordenada.dart';

enum PerfilRuta { aPie, enCoche }

/// Trayecto hacia un atractivo (docs/03, sección 2).
/// No es `const` porque valida rangos y la fecha UTC.
final class Ruta {
  Ruta({
    required this.id,
    required this.atractivoDestinoId,
    required this.origen,
    required this.destino,
    required this.distanciaMetros,
    required this.duracionSegundos,
    required this.perfil,
    required this.geometria,
    required this.fechaCalculoUtc,
    this.usuarioId,
  }) : assert(id.isNotEmpty, 'El id es obligatorio'),
       assert(distanciaMetros >= 0, 'La distancia no puede ser negativa'),
       assert(duracionSegundos >= 0, 'La duración no puede ser negativa'),
       assert(fechaCalculoUtc.isUtc, 'La fecha debe estar en UTC');

  final String id;
  final String? usuarioId;
  final String atractivoDestinoId;
  final Coordenada origen;
  final Coordenada destino;
  final int distanciaMetros;
  final int duracionSegundos;
  final PerfilRuta perfil;

  /// Polilínea del trayecto.
  final List<Coordenada> geometria;
  final DateTime fechaCalculoUtc;
}
