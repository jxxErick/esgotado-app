package br.dev.erick.soldout.booking.exception;

/**
 * A hold for an event with a waiting room came without a valid pass (403, RF26); the screen sends the customer to the
 * line.
 */
public class QueuePassException extends ForbiddenException {

    private QueuePassException(String detail) {
        super(detail);
    }

    public static QueuePassException missing() {
        return new QueuePassException(
                "Este evento tem fila virtual: entre na sala de espera e, quando chegar sua vez, escolha os assentos.");
    }

    public static QueuePassException invalid() {
        return new QueuePassException("Esse passe da fila não vale aqui. Entre na sala de espera deste evento.");
    }

    public static QueuePassException expired() {
        return new QueuePassException("Seu passe da fila venceu. Entre na sala de espera de novo.");
    }
}
