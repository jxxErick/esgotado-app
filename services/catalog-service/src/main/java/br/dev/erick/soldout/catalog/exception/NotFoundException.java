package br.dev.erick.soldout.catalog.exception;

/** What the caller asked for does not exist (404). The message is the pt-BR detail. */
public class NotFoundException extends RuntimeException {

    public NotFoundException(String detail) {
        super(detail);
    }
}
