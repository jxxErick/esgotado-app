import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:share_plus/share_plus.dart';
import 'package:soldout/data/services/share_service.dart';

void main() {
  test('hands the words over, from the button that was touched', () async {
    final shared = <ShareParams>[];
    final service = ShareService(
      share: (what) async {
        shared.add(what);
        return ShareResult.unavailable;
      },
    );

    await service.share(
      'Noite do Rock\nhttps://esgotado.invalid/eventos/1',
      subject: 'Noite do Rock',
      from: const Rect.fromLTWH(300, 40, 48, 48),
    );

    expect(shared.single.text, contains('https://esgotado.invalid/eventos/1'));
    expect(shared.single.subject, 'Noite do Rock');
    expect(
      shared.single.sharePositionOrigin,
      const Rect.fromLTWH(300, 40, 48, 48),
    );
  });
}
