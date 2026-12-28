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

  test('only a no of the server is a refusal', () {
    ServerFailure withStatus(int status) => ServerFailure(
      status: status,
      type: 'about:blank',
      title: 'Não',
      detail: 'Não deu.',
    );

    expect(withStatus(409).isRefusal, isTrue);
    expect(withStatus(422).isRefusal, isTrue);
    // It did not even look at it.
    expect(withStatus(429).isRefusal, isFalse);
    expect(withStatus(503).isRefusal, isFalse);
    expect(const OfflineFailure().isRefusal, isFalse);
    expect(const NoAnswerFailure().isRefusal, isFalse);
  });
}
