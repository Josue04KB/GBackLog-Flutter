const _acentos = {'a': 'aá', 'e': 'eé', 'i': 'ií', 'o': 'oó', 'u': 'uúü'};

String normalizarTitulo(String titulo) {
  var result = titulo.trim().toLowerCase();
  for (final entry in _acentos.entries) {
    for (final acento in entry.value.substring(1).split('')) {
      result = result.replaceAll(acento, entry.key);
    }
  }
  return result;
}

// Cada carácter de la búsqueda es literal. Solo se amplían las vocales
// para encontrar, por ejemplo, Pokémon al escribir Pokemon.
String patronDeTitulo(String texto) =>
    normalizarTitulo(texto).runes.map((rune) {
      final letra = String.fromCharCode(rune);
      final variantes = _acentos[letra];
      return variantes == null ? RegExp.escape(letra) : '[$variantes]';
    }).join();
