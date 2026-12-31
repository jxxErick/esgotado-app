import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/notice.dart';
import 'package:soldout/domain/models/notice_status.dart';

void main() {
  for (final (kind, choice, access, status)
      in const <(NoticeKind, bool?, NoticeAccess, NoticeStatus)>[
        // The turn only for who asks for it, whatever the phone says.
        (.turn, null, .onTime, .off),
        (.turn, null, .denied, .off),
        (.turn, false, .onTime, .off),
        (.turn, true, .denied, .blocked),
        (.turn, true, .late, .late),
        (.turn, true, .onTime, .on),
        // The day of the event for everybody that the phone lets through.
        (.eventDay, null, .onTime, .on),
        (.eventDay, null, .denied, .unasked),
        (.eventDay, false, .onTime, .off),
        (.eventDay, false, .denied, .off),
        (.eventDay, true, .denied, .blocked),
        (.eventDay, true, .onTime, .on),
      ]) {
    final person = switch (choice) {
      null => 'did not say',
      true => 'wants it',
      false => 'does not want it',
    };
    test('${kind.name}, the person $person, the phone says ${access.name}', () {
      expect(NoticeStatus.of(kind, choice: choice, access: access), status);
    });
  }

  test('only two of them bring a notice', () {
    expect(NoticeStatus.values.where((it) => it.isComing), <NoticeStatus>[
      .late,
      .on,
    ]);
  });
}
