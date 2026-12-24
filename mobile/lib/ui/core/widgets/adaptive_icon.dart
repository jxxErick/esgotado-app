import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

/// What an icon says. Each system has its own drawing of it.
enum AppIcon(final IconData _android, final IconData _iPhone) {
  account(Icons.person_outline, CupertinoIcons.person),
  events(Icons.article_outlined, CupertinoIcons.doc_plaintext),
  info(Icons.info_outline, CupertinoIcons.info_circle),
  next(Icons.chevron_right, CupertinoIcons.chevron_right),
  tickets(Icons.confirmation_number_outlined, CupertinoIcons.ticket);

  IconData on(TargetPlatform platform) => switch (platform) {
    .iOS || .macOS => _iPhone,
    _ => _android,
  };
}

/// Always goes along with words, so a screen reader skips it.
class const AdaptiveIcon(final AppIcon icon, {final Color? color, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) =>
      Icon(icon.on(Theme.of(context).platform), color: color);
}
