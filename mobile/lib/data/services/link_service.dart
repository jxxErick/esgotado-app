import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

typedef Launch = Future<bool> Function(Uri address, {LaunchMode mode});

/// Opens what belongs to another app.
class const LinkService({final Launch _launch = launchUrl}) {
  /// Shows a place in the map of the phone, and tells whether there was one.
  Future<bool> openMap(String place) async {
    if (defaultTargetPlatform == .iOS) {
      return await _open(Uri.https('maps.apple.com', '/', {'q': place}));
    }
    // Any map app answers to geo:, and it opens in the one the person likes.
    final search = Uri.encodeComponent(place);
    return await _open(Uri.parse('geo:0,0?q=$search')) ||
        await _open(
          Uri.https('www.google.com', '/maps/search/', {
            'api': '1',
            'query': place,
          }),
        );
  }

  /// Shows a page of the site in the browser of the phone, and tells whether
  /// there was one.
  Future<bool> openPage(Uri page) => _open(page);

  Future<bool> _open(Uri address) async {
    try {
      return await _launch(address, mode: LaunchMode.externalApplication);
    } on PlatformException {
      // How Android says that no app knows the address.
      return false;
    }
  }
}
