import 'package:flutter/widgets.dart';

/// How this copy of the app was built.
class AppConfig({
  required String site,

  /// The demo loses its internet at a touch, for whoever wants to see what is
  /// left. The real app has the one of the phone, and this is null.
  final ValueNotifier<bool>? demoInternet,

  /// Everybody in the demo buys at the same time while it is on. In the real
  /// app, that is up to the event.
  final ValueNotifier<bool>? demoCrowd,

  /// Makes the lines of the demo end soon. A real one goes at its own pace.
  final VoidCallback? hurryDemoLines,

  /// The next one to come in the demo works at the gate. In the real app, that
  /// is up to the account.
  final VoidCallback? callDemoGate,

  /// The app of the bank, open at a charge. The real app opens the one that is
  /// a page of the site.
  final Widget Function(String chargeId)? demoBank,
}) {
  /// The real app, on the server of `--dart-define=SITE_URL=…`.
  factory fromEnvironment() => AppConfig(
    site: const String.fromEnvironment(
      'SITE_URL',
      defaultValue: 'http://localhost:8040',
    ),
  );

  /// The demo calls no server; `.invalid` is an address that never exists.
  factory demo({
    ValueNotifier<bool>? internet,
    ValueNotifier<bool>? crowd,
    VoidCallback? hurryLines,
    VoidCallback? callTheGate,
    Widget Function(String chargeId)? bank,
  }) => AppConfig(
    site: 'https://esgotado.invalid',
    demoInternet: internet ?? ValueNotifier(true),
    demoCrowd: crowd ?? ValueNotifier(false),
    hurryDemoLines: hurryLines,
    callDemoGate: callTheGate,
    demoBank: bank,
  );

  /// The one in pubspec.yaml.
  static const version = '0.1.0';

  /// The API and the login live under this address.
  final Uri siteUrl = _checked(site);

  bool get isDemo => demoInternet != null;
}

/// Dart's own connections skip the block that Android and iOS put on plain
/// http, so the app does the checking: anything but https stays on the cable.
Uri _checked(String site) {
  final url = Uri.tryParse(site);
  final isSafe = switch (url) {
    Uri(scheme: 'https', :final host) => host.isNotEmpty,
    Uri(scheme: 'http', host: 'localhost') => true,
    _ => false,
  };
  if (url == null || !isSafe) {
    throw ArgumentError.value(
      site,
      'SITE_URL',
      'must be https, or http on localhost',
    );
  }
  if (url.origin != site) {
    throw ArgumentError.value(site, 'SITE_URL', 'must be only ${url.origin}');
  }
  return url;
}
