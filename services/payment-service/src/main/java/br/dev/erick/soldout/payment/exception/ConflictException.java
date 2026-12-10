package br.dev.erick.soldout.payment.exception;

/** The state changed under the caller, such as a charge that was already paid (409). */
public class ConflictException extends RuntimeException {

    public ConflictException(String detail) {
        super(detail);
    }
}
