import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/ui/core/duration_words.dart';
import 'package:soldout/ui/core/widgets/countdown.dart';

void main() {
  /// What was on the screen, each time that it was built.
  late List<String> seen;

  setUp(() => seen = []);

  Widget countdownTo(DateTime until) => Countdown(
    until: until,
    now: () => clock.now(),
    builder: (_, left) {
      seen.add(left.clockWords);
      return const SizedBox.shrink();
    },
  );

  Future<void> pass(WidgetTester tester, int milliseconds) async {
    for (var gone = 0; gone < milliseconds; gone += 100) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('goes through each second, and only once', (tester) async {
    final until = clock.now().add(const Duration(milliseconds: 3400));
    await tester.pumpWidget(countdownTo(until));

    await pass(tester, 6000);

    expect(seen, ['0:04', '0:03', '0:02', '0:01', '0:00']);
  });

  testWidgets('starts again with another time', (tester) async {
    final start = clock.now();
    await tester.pumpWidget(countdownTo(start.add(const Duration(seconds: 1))));
    await pass(tester, 2000);
    seen.clear();

    await tester.pumpWidget(countdownTo(start.add(const Duration(seconds: 4))));
    await pass(tester, 3000);

    expect(seen, ['0:02', '0:01', '0:00']);
  });

  testWidgets('has nothing to count when the time is over', (tester) async {
    await tester.pumpWidget(
      countdownTo(clock.now().subtract(const Duration(hours: 1))),
    );
    await pass(tester, 2000);

    expect(seen, ['0:00']);
  });
}
