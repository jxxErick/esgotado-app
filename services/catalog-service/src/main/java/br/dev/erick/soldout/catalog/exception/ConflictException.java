package br.dev.erick.soldout.catalog.exception;

/** The state changed under the caller, such as an event that is already published (409). */
public class ConflictException extends RuntimeException {

    public ConflictException(String detail) {
        super(detail);
    }
}
