import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

/// What an icon says. Each system has its own drawing of it.
enum AppIcon(final IconData _android, final IconData _iPhone) {
  account(Icons.person_outline, CupertinoIcons.person),
  back(Icons.arrow_back, CupertinoIcons.back),

  /// The set of the iPhone has none.
  bank(Icons.account_balance_outlined, Icons.account_balance_outlined),
  bell(Icons.notifications_none, CupertinoIcons.bell),
  chosen(Icons.check, CupertinoIcons.check_mark),
  close(Icons.close, CupertinoIcons.xmark),
  copy(Icons.copy_outlined, CupertinoIcons.doc_on_doc),
  events(Icons.article_outlined, CupertinoIcons.doc_plaintext),
  fold(Icons.expand_less, CupertinoIcons.chevron_up),
  info(Icons.info_outline, CupertinoIcons.info_circle),
  light(Icons.bolt_outlined, CupertinoIcons.bolt),
  list(Icons.format_list_bulleted, CupertinoIcons.list_bullet),
  next(Icons.chevron_right, CupertinoIcons.chevron_right),
  offline(Icons.cloud_off_outlined, CupertinoIcons.wifi_slash),
  options(Icons.expand_more, CupertinoIcons.chevron_down),
  place(Icons.place_outlined, CupertinoIcons.placemark),
  problem(Icons.error_outline, CupertinoIcons.exclamationmark_circle),
  scan(Icons.qr_code_scanner, CupertinoIcons.qrcode_viewfinder),
  search(Icons.search, CupertinoIcons.search),
  seats(Icons.apps, CupertinoIcons.square_grid_2x2),
  share(Icons.share_outlined, CupertinoIcons.share),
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
