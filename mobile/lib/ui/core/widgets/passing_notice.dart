import 'package:material_ui/material_ui.dart';

/// Tells something that asks for nothing, on a strip that leaves by itself. The
/// newest one takes the place of the others.
void showPassingNotice(BuildContext context, String words) =>
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(words)));
