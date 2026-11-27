import 'package:smart_tourism_ar/core/domain/puertos/permisos_puerto.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/tipo_permiso.dart';

final class PermisosFake implements PermisosPuerto {
  PermisosFake([this.respuesta = EstadoPermiso.concedido]);

  EstadoPermiso respuesta;
  int ajustesAbiertos = 0;

  @override
  Future<EstadoPermiso> estado(TipoPermiso permiso) async => respuesta;

  @override
  Future<EstadoPermiso> solicitar(TipoPermiso permiso) async => respuesta;

  @override
  Future<bool> abrirAjustes() async {
    ajustesAbiertos++;
    return true;
  }
}
