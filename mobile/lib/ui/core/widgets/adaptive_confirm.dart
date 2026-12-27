import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_colors.dart';

/// Asks before something that cannot be undone, in the manner of each system.
/// Closing the question is the same as saying no.
Future<bool> confirmFirst(
  BuildContext context, {
  required String title,
  required String detail,

  /// The buttons say what happens, for nobody to have to read the rest.
  required String yes,
  required String no,
}) async {
  final isSure = await showAdaptiveDialog<bool>(
    context: context,
    builder: (_) =>
        ConfirmDialog(title: title, detail: detail, yes: yes, no: no),
  );
  return isSure ?? false;
}

/// What [confirmFirst] shows.
class const ConfirmDialog({
  required final String title,
  required final String detail,
  required final String yes,
  required final String no,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => AlertDialog.adaptive(
    title: Text(title),
    content: Text(detail),
    actions: [
      _Answer(label: no, isYes: false),
      _Answer(label: yes, isYes: true),
    ],
  );
}

class const _Answer({required final String label, required final bool isYes})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    void answer() => Navigator.pop(context, isYes);
    final words = Text(label);
    // The red that the iPhone has for this is too light to be read.
    final color = isYes ? AppColors.vermilionDeep : AppColors.ink;
    return switch (Theme.of(context).platform) {
      .iOS || .macOS => CupertinoDialogAction(
        onPressed: answer,
        isDefaultAction: !isYes,
        textStyle: TextStyle(color: color),
        child: words,
      ),
      _ => TextButton(
        onPressed: answer,
        style: TextButton.styleFrom(foregroundColor: color),
        child: words,
      ),
    };
  }
}
