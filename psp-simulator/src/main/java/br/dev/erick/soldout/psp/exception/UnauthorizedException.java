package br.dev.erick.soldout.psp.exception;

/** The merchant's API key is wrong (401). */
public class UnauthorizedException extends RuntimeException {

    public UnauthorizedException(String detail) {
        super(detail);
    }
}
