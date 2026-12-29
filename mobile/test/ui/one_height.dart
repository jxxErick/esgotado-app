import 'dart:typed_data';

/// The same [font], with one height for its letters.
///
/// A font writes it in two places, and not always the same: Windows reads the
/// one in `OS/2`, and Linux and the phones the one in `hhea`. In Roboto, two
/// texts on the same line end up 0.13 pixel higher in one of them, and
/// everything below them moves along. Here Windows reads what a phone reads.
ByteData withOneHeight(ByteData font) {
  final copy = ByteData.sublistView(
    Uint8List.fromList(Uint8List.sublistView(font)),
  );
  final tables = {
    for (var i = 0; i < copy.getUint16(4); i++)
      _nameAt(copy, 12 + 16 * i): copy.getUint32(12 + 16 * i + 8),
  };
  if (tables case {'hhea': final phones, 'OS/2': final windows}) {
    copy
      ..setUint16(windows + 74, copy.getInt16(phones + 4))
      ..setUint16(windows + 76, -copy.getInt16(phones + 6));
  }
  return copy;
}

String _nameAt(ByteData font, int place) =>
    String.fromCharCodes(Uint8List.sublistView(font, place, place + 4));
