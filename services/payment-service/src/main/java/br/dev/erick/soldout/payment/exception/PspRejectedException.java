package br.dev.erick.soldout.payment.exception;

/** The bank refused the request itself (a 4xx): sending it again would get the same answer. */
public class PspRejectedException extends RuntimeException {

    private final int status;

    public PspRejectedException(int status, String message, Throwable cause) {
        super(message, cause);
        this.status = status;
    }

    public int getStatus() {
        return status;
    }
}
