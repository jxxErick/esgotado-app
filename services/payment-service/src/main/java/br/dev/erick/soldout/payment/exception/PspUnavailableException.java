package br.dev.erick.soldout.payment.exception;

/** The bank did not answer in time, answered with an error of its own, or the circuit is open: try again later. */
public class PspUnavailableException extends RuntimeException {

    public PspUnavailableException(String message, Throwable cause) {
        super(message, cause);
    }
}
