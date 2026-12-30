import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';

/// Aviso no bloqueante sobre el origen de los datos mostrados.
enum AvisoCatalogo {
  /// Sin red: se muestra la caché (RF-02-E02).
  sinConexion,

  /// El refresco falló (timeout u otro): se conserva la caché (RF-02-E07).
  noActualizado,
}

/// Estado inmutable del catálogo.
sealed class EstadoCatalogo {
  const EstadoCatalogo();
}

/// Primera lectura de SQLite en curso.
final class CatalogoCargando extends EstadoCatalogo {
  const CatalogoCargando();
}

/// No se pudo leer la caché local; se puede reintentar.
final class CatalogoConError extends EstadoCatalogo {
  const CatalogoConError();
}

/// Catálogo leído de SQLite. [atractivos] ya viene filtrado por [texto].
final class CatalogoListo extends EstadoCatalogo {
  const CatalogoListo({required this.atractivos, this.texto = '', this.aviso});

  final List<AtractivoTuristico> atractivos;
  final String texto;
  final AvisoCatalogo? aviso;

  bool get hayBusqueda => texto.trim().isNotEmpty;
}
