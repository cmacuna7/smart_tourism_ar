import 'dart:typed_data';

enum FormatoPixel { yuv420, nv21, rgba8888 }

/// Rotaciones válidas del fotograma, en grados.
const List<int> kRotacionesValidas = [0, 90, 180, 270];

/// Fotograma de cámara en memoria; nunca se persiste (RNF-11).
/// No es `const` porque valida la rotación.
final class FotogramaImagen {
  FotogramaImagen({
    required this.bytes,
    required this.ancho,
    required this.alto,
    required this.formato,
    required this.rotacionGrados,
  }) : assert(ancho > 0 && alto > 0, 'Dimensiones inválidas'),
       assert(kRotacionesValidas.contains(rotacionGrados), 'Rotación inválida');

  final Uint8List bytes;
  final int ancho;
  final int alto;
  final FormatoPixel formato;

  /// 0, 90, 180 o 270.
  final int rotacionGrados;
}
