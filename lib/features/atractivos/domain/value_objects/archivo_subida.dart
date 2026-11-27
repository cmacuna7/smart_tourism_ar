import 'dart:typed_data';

/// Archivo a subir por el administrador (contrato de docs/03, sección 6.3).
final class ArchivoSubida {
  const ArchivoSubida({
    required this.nombre,
    required this.bytes,
    required this.tipoMime,
  });

  final String nombre;
  final Uint8List bytes;
  final String tipoMime;
}
