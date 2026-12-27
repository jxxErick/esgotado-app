import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/data/services/link_service.dart';
import 'package:url_launcher/url_launcher.dart';

void main() {
  const place = 'Casa da Praça, Rua São Bento, 10, Olinda';
  late List<Uri> opened;

  /// A phone with an app for these kinds of address, and no other.
  LinkService phoneThatKnows(Set<String> schemes) => LinkService(
    launch: (address, {mode = LaunchMode.platformDefault}) async {
      opened.add(address);
      expect(mode, LaunchMode.externalApplication);
      if (schemes.contains(address.scheme)) return true;
      throw PlatformException(code: 'ACTIVITY_NOT_FOUND');
    },
  );

  setUp(() => opened = []);
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('on Android, any map app will do', () async {
    debugDefaultTargetPlatformOverride = .android;

    expect(await phoneThatKnows({'geo', 'https'}).openMap(place), isTrue);

    expect(opened.single.scheme, 'geo');
    expect(opened.single.queryParameters, {'q': place});
    expect('${opened.single}', startsWith('geo:0,0?q=Casa%20da%20Pra%C3%A7a'));
  });

  test('without one, the map opens in the browser', () async {
    debugDefaultTargetPlatformOverride = .android;

    expect(await phoneThatKnows({'https'}).openMap(place), isTrue);

    expect(opened.last.host, 'www.google.com');
    expect(opened.last.queryParameters, {'api': '1', 'query': place});
  });

  test('on the iPhone it is the map of Apple', () async {
    debugDefaultTargetPlatformOverride = .iOS;

    expect(await phoneThatKnows({'https'}).openMap(place), isTrue);

    expect(opened.single.host, 'maps.apple.com');
    expect(opened.single.queryParameters, {'q': place});
  });

  test('a page of the site opens in the browser', () async {
    final page = Uri.parse('https://esgotado.test/checkout/hold-1');

    expect(await phoneThatKnows({'https'}).openPage(page), isTrue);
    expect(opened, [page]);

    expect(await phoneThatKnows({}).openPage(page), isFalse);
  });

  test('says when there was nothing to open it with', () async {
    for (final platform in <TargetPlatform>[.android, .iOS]) {
      debugDefaultTargetPlatformOverride = platform;

      expect(await phoneThatKnows({}).openMap(place), isFalse);
    }
  });
}
