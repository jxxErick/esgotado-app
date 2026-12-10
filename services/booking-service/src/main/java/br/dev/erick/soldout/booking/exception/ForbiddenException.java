package br.dev.erick.soldout.booking.exception;

/** The caller is signed in but the resource belongs to someone else (403). */
public class ForbiddenException extends RuntimeException {

    public ForbiddenException(String detail) {
        super(detail);
    }
}
