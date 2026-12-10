package br.dev.erick.soldout.psp.exception;

/** The state changed under the caller, such as a charge that was already refunded (409). */
public class ConflictException extends RuntimeException {

    public ConflictException(String detail) {
        super(detail);
    }
}
