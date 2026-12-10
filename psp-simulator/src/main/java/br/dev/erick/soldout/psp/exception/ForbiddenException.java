package br.dev.erick.soldout.psp.exception;

/** The caller sent an API key that is not allowed (403). */
public class ForbiddenException extends RuntimeException {

    public ForbiddenException(String detail) {
        super(detail);
    }
}
