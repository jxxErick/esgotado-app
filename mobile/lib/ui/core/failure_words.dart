import 'package:soldout/domain/models/failure.dart';

extension FailureWords on Failure {
  /// What happened, and what to do about it. The server says it for itself.
  ({String title, String detail}) get words => switch (this) {
    OfflineFailure() => (
      title: 'Sem internet',
      detail: 'Confira a conexão e tente de novo.',
    ),
    NoAnswerFailure() => (
      title: 'Sem resposta',
      detail: 'Não deu para saber se funcionou. Confira antes de repetir.',
    ),
    ServerFailure(:final title, :final detail) => (
      title: title,
      detail: detail,
    ),
    SessionEndedFailure() => (
      title: 'Você saiu da conta',
      detail: 'Entre de novo para continuar.',
    ),
    SignInFailure() => (
      title: 'Não deu para entrar',
      detail:
          'A página de login não respondeu como devia. Tente de novo em '
          'instantes.',
    ),
  };
}
