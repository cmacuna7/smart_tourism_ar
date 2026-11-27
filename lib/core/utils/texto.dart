/// Equivalencias de letras con tilde del español (y afines) a su base.
const Map<String, String> _plegados = {
  'á': 'a',
  'à': 'a',
  'ä': 'a',
  'â': 'a',
  'é': 'e',
  'è': 'e',
  'ë': 'e',
  'ê': 'e',
  'í': 'i',
  'ì': 'i',
  'ï': 'i',
  'î': 'i',
  'ó': 'o',
  'ò': 'o',
  'ö': 'o',
  'ô': 'o',
  'ú': 'u',
  'ù': 'u',
  'ü': 'u',
  'û': 'u',
  'ñ': 'n',
  'ç': 'c',
};

/// Minúsculas y sin tildes ni diéresis (`Ñaupa` -> `naupa`), para comparar
/// texto escrito por personas. Dart puro.
String plegarTexto(String texto) {
  final buffer = StringBuffer();
  for (final letra in texto.toLowerCase().split('')) {
    buffer.write(_plegados[letra] ?? letra);
  }
  return buffer.toString();
}
