import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/domain/models/result.dart';
import 'package:soldout/ui/core/command.dart';

void main() {
  test('says it is running until the answer comes', () async {
    final answer = Completer<Result<int>>();
    final command = Command0(() => answer.future);
    final seen = <(bool, Result<int>?)>[];
    command.addListener(() => seen.add((command.isRunning, command.result)));

    expect(command.isRunning, isFalse);
    expect(command.result, isNull);

    final run = command.execute();
    const seven = Ok(7);
    answer.complete(seven);
    await run;

    expect(seen, [(true, null), (false, seven)]);
  });

  test('ignores the second touch while the first is out', () async {
    var touches = 0;
    final answer = Completer<Result<void>>();
    final command = Command1<void, String>((seat) {
      touches++;
      return answer.future;
    });

    final first = command.execute('C7');
    await command.execute('C7');
    answer.complete(const Ok(null));
    await first;

    expect(touches, 1);
  });

  test('runs again after a failure, and forgets it', () async {
    final answers = <Result<int>>[const Failed(OfflineFailure()), const Ok(1)];
    final command = Command0(() async => answers.removeAt(0));

    await command.execute();
    expect(command.result, isA<Failed<int>>());

    final second = command.execute();
    expect(command.result, isNull);
    await second;
    expect(command.result, isA<Ok<int>>());
  });

  test('does not stay running when the action throws', () async {
    final command = Command0<int>(() async => throw StateError('a bug'));

    await expectLater(command.execute(), throwsStateError);

    expect(command.isRunning, isFalse);
    expect(command.result, isNull);
  });

  test('keeps quiet when the screen closed before the answer', () async {
    final answer = Completer<Result<int>>();
    final command = Command0(() => answer.future);

    final run = command.execute();
    command.dispose();
    answer.complete(const Ok(7));

    await expectLater(run, completes);
  });
}
