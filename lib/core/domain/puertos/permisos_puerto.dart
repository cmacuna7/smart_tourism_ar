import 'package:smart_tourism_ar/core/domain/value_objects/tipo_permiso.dart';

enum EstadoPermiso { concedido, denegado, denegadoPermanente }

/// Permisos de hardware (docs/03, sección 6.8).
abstract class PermisosPuerto {
  Future<EstadoPermiso> estado(TipoPermiso permiso);

  Future<EstadoPermiso> solicitar(TipoPermiso permiso);

  Future<bool> abrirAjustes();
}
