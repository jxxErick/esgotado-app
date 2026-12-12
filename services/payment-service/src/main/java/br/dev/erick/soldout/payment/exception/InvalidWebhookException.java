package br.dev.erick.soldout.payment.exception;

/** The webhook's signature or timestamp does not hold (401); the bank tries again, and a forger gets nowhere. */
public class InvalidWebhookException extends RuntimeException {

    public InvalidWebhookException(String message) {
        super(message);
    }
}
