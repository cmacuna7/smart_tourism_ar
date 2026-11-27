/// Máximo de datos clave del panel AR.
const int kMaxDatosClaveAr = 5;

/// Máximo de caracteres por dato clave.
const int kMaxCaracteresDatoClaveAr = 140;

/// Contenido del panel 2D que se muestra en la escena AR.
/// No es `const` porque valida el contenido de la lista.
final class ContenidoAr {
  ContenidoAr({
    required this.titulo,
    required this.datosClave,
    this.modelo3dUrl,
  }) : assert(titulo.isNotEmpty, 'El título es obligatorio'),
       assert(
         datosClave.length <= kMaxDatosClaveAr,
         'Máximo $kMaxDatosClaveAr datos clave',
       ),
       assert(
         datosClave.every((d) => d.length <= kMaxCaracteresDatoClaveAr),
         'Cada dato clave admite hasta $kMaxCaracteresDatoClaveAr caracteres',
       );

  final String titulo;
  final List<String> datosClave;

  /// Posterior al MVP (P-10).
  final String? modelo3dUrl;
}
