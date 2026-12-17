package br.dev.erick.soldout.psp.exception;

/** The bank fails a call on purpose, in chaos mode: the answer is a 503, as from a bank that is down. */
public class BankUnavailableException extends RuntimeException {

    public BankUnavailableException(String message) {
        super(message);
    }
}
