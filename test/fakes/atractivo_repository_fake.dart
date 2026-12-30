import 'dart:async';

import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/errors/resultado.dart';
import 'package:smart_tourism_ar/core/utils/texto.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/imagen_atractivo.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/repositories/atractivo_repository.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/value_objects/archivo_subida.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/value_objects/filtro_catalogo.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/value_objects/resumen_refresco.dart';

/// Repositorio de atractivos en memoria para las pruebas de presentación.
/// Imita al real: lectura "local" (con filtro por nombre sin tildes y solo
/// activos) y refresco remoto configurable.
class AtractivoRepositoryFake implements AtractivoRepository {
  AtractivoRepositoryFake({List<AtractivoTuristico>? atractivos})
    : local = [...?atractivos];

  /// Contenido de la caché local.
  List<AtractivoTuristico> local;

  /// Si no es `null`, las lecturas locales fallan con esto.
  Failure? falloLectura;

  /// Resultado del refresco. Por defecto éxito sin cambios.
  Future<Resultado<ResumenRefresco>> Function() alRefrescar = () async =>
      const Exito(ResumenRefresco(nuevos: 0, actualizados: 0, desactivados: 0));

  /// Qué se aplica a `local` cuando el refresco tiene éxito.
  void Function()? efectoRefresco;

  /// Si no es `null`, las lecturas del catálogo esperan a que se complete
  /// (para observar el estado "cargando").
  Completer<void>? compuerta;

  /// Gancho previo a cada lectura (recibe el texto buscado), para simular
  /// lecturas lentas por búsqueda.
  Future<void> Function(String? texto)? antesDeLeer;

  int lecturasCatalogo = 0;
  int refrescos = 0;
  final List<String?> textosBuscados = [];

  @override
  Future<Resultado<List<AtractivoTuristico>>> obtenerCatalogo({
    FiltroCatalogo filtro = const FiltroCatalogo(),
  }) async {
    lecturasCatalogo++;
    await compuerta?.future;
    await antesDeLeer?.call(filtro.texto);
    textosBuscados.add(filtro.texto);
    final fallo = falloLectura;
    if (fallo != null) return Fallo(fallo);
    final buscado = plegarTexto(filtro.texto ?? '');
    return Exito([
      for (final a in local)
        if ((!filtro.soloActivos || a.activo) &&
            plegarTexto(a.nombre).contains(buscado))
          a,
    ]);
  }

  @override
  Future<Resultado<AtractivoTuristico>> obtenerPorId(String id) async {
    final fallo = falloLectura;
    if (fallo != null) return Fallo(fallo);
    for (final a in local) {
      if (a.id == id) return Exito(a);
    }
    return const Fallo(NoEncontradoFailure());
  }

  @override
  Future<Resultado<ResumenRefresco>> refrescarCatalogo() async {
    refrescos++;
    final resultado = await alRefrescar();
    if (resultado is Exito) efectoRefresco?.call();
    return resultado;
  }

  @override
  Future<Resultado<AtractivoTuristico>> obtenerPorEtiqueta(
    String etiquetaModelo,
  ) => throw UnimplementedError();

  @override
  Future<Resultado<AtractivoTuristico>> guardar(AtractivoTuristico atractivo) =>
      throw UnimplementedError();

  @override
  Future<Resultado<void>> desactivar({
    required String id,
    required int versionEsperada,
  }) => throw UnimplementedError();

  @override
  Future<Resultado<ImagenAtractivo>> subirImagen({
    required String atractivoId,
    required ArchivoSubida archivo,
  }) => throw UnimplementedError();
}
