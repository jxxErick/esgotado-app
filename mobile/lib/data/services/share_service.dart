import 'dart:ui';

import 'package:share_plus/share_plus.dart';

typedef Share = Future<ShareResult> Function(ShareParams what);

/// Hands something to another app, for the person to choose which.
class ShareService({Share? share}) {
  final Share _share = share ?? SharePlus.instance.share;

  /// On an iPad the options come out of a point of the screen: the button that
  /// was touched, which is at [from].
  Future<void> share(
    String text, {
    required String subject,
    required Rect from,
  }) => _share(
    ShareParams(text: text, subject: subject, sharePositionOrigin: from),
  );
}
