import 'package:flutter_test/flutter_test.dart';
import 'package:soldout/domain/models/failure.dart';
import 'package:soldout/ui/core/failure_words.dart';

void main() {
  test('the server speaks for itself', () {
    const failure = ServerFailure(
      status: 404,
      type: 'urn:soldout:problem:not-found',
      title: 'Não encontrado',
      detail: 'Evento não encontrado.',
    );

    expect(failure.words.title, 'Não encontrado');
    expect(failure.words.detail, 'Evento não encontrado.');
  });

  test('both fit in a line', () {
    expect(
      const OfflineFailure().sentence,
      'Sem internet. Confira a conexão e tente de novo.',
    );
  });

  test('in a line, the server goes straight to what happened', () {
    const failure = ServerFailure(
      status: 409,
      type: 'urn:soldout:problem:conflict',
      title: 'Conflito',
      detail: 'Essa reserva já virou um pedido.',
    );

    expect(failure.sentence, 'Essa reserva já virou um pedido.');
  });

  test('of the others, the app says what happened and what to do', () {
    for (final failure in const <Failure>[
      OfflineFailure(),
      NoAnswerFailure(),
      SessionEndedFailure(),
      SignInFailure(),
    ]) {
      final (:title, :detail) = failure.words;

      expect(title, isNotEmpty);
      expect(detail, endsWith('.'));
      expect('$title $detail', isNot(contains('!')));
    }
  });
}
