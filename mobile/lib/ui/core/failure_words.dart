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
    NotKeptFailure() => (
      title: 'Não deu para guardar',
      detail: 'O aparelho não deixou gravar. Libere espaço e tente de novo.',
    ),
    // Nobody signed out: it was the login that ended.
    SessionEndedFailure() => (
      title: 'Seu login terminou',
      detail: 'Entre de novo para continuar.',
    ),
    SignInFailure() => (
      title: 'Não deu para entrar',
      detail:
          'A página de login não respondeu como devia. Tente de novo em '
          'instantes.',
    ),
  };

  /// The [words] in a single line, for a notice that passes. The title of the
  /// server only names the kind of problem ("Conflito"), and stays out of it.
  String get sentence => switch (this) {
    ServerFailure(:final detail) => detail,
    _ => '${words.title}. ${words.detail}',
  };
}
