import 'package:flutter/widgets.dart';

/// Words in the letter of the poster.
///
/// The capitals are for the eyes: a screen reader gets the words as written, or
/// it could spell them. They follow the size the reader chose up to 130%, since
/// a title at twice the size would not fit the phone.
class const Lettering(
  final String words, {
  required final TextStyle style,

  /// Screen readers jump from title to title.
  final bool isTitle = false,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Semantics(
    // What comes next is not a part of the title.
    container: isTitle,
    header: isTitle,
    child: Text(
      words.toUpperCase(),
      semanticsLabel: words,
      style: style,
      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
    ),
  );
}
