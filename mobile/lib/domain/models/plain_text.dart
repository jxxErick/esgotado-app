/// "João" and "joao" are the same to whoever is looking for it, as they are to
/// the server.
extension PlainText on String {
  static const _accents = {
    'á': 'a',
    'à': 'a',
    'â': 'a',
    'ã': 'a',
    'é': 'e',
    'ê': 'e',
    'í': 'i',
    'ó': 'o',
    'ô': 'o',
    'õ': 'o',
    'ú': 'u',
    'ü': 'u',
    'ç': 'c',
  };

  static final _accented = RegExp('[áàâãéêíóôõúüç]');

  /// In small letters, with no accent and no space around.
  String get plain => trim().toLowerCase().replaceAllMapped(
    _accented,
    (letter) => _accents[letter[0]] ?? '',
  );
}

extension PlainOrder on Iterable<String> {
  /// Each one once, in alphabetical order: "Águas Belas" comes before "Belém".
  List<String> get inOrder =>
      toSet().toList()..sort((one, other) => one.plain.compareTo(other.plain));
}
