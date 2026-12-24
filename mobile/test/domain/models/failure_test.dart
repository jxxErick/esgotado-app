import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/failure.dart';

void main() {
  test('a problem goes by its short name', () {
    const failure = ServerFailure(
      status: 409,
      type: 'urn:soldout:problem:seat-unavailable',
      title: 'Assento indisponível',
      detail: 'Alguém reservou antes.',
    );

    expect(failure.isA('seat-unavailable'), isTrue);
    expect(failure.isA('seat'), isFalse);
    expect(failure.isA('active-hold'), isFalse);
  });
}
