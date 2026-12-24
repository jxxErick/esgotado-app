import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:soldout/data/services/http/server_clock_client.dart';
import 'package:soldout/domain/models/server_clock.dart';

void main() {
  final url = Uri.parse('https://esgotado.invalid/api');
  final phone = DateTime.utc(2027, 1, 16, 21, 3);

  Future<DateTime> hourAfter(http.Response answer) =>
      withClock(Clock.fixed(phone), () async {
        final serverClock = ServerClock();
        await ServerClockClient(
          clock: serverClock,
          inner: MockClient((_) async => answer),
        ).get(url);
        return serverClock.now();
      });

  test('learns the hour from the answers, the refusals too', () async {
    const headers = {'date': 'Sat, 16 Jan 2027 21:00:00 GMT'};
    final server = DateTime.utc(2027, 1, 16, 21);

    for (final status in [200, 409, 503]) {
      expect(
        (await hourAfter(http.Response('', status, headers: headers)))
            .difference(server),
        lessThanOrEqualTo(const Duration(seconds: 1)),
      );
    }
  });

  test(
    'an answer without a date, or with a broken one, changes nothing',
    () async {
      expect(await hourAfter(http.Response('', 200)), phone);
      expect(
        await hourAfter(http.Response('', 200, headers: {'date': 'hoje'})),
        phone,
      );
    },
  );
}
