package br.dev.erick.soldout.booking.exception;

/** The state changed under the caller, such as a seat someone else just took (409). */
public class ConflictException extends RuntimeException {

    public ConflictException(String detail) {
        super(detail);
    }
}
