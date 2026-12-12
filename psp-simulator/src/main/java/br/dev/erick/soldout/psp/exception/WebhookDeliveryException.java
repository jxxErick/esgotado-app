package br.dev.erick.soldout.psp.exception;

/** The merchant did not take a webhook; the delivery job tries again later. */
public class WebhookDeliveryException extends RuntimeException {

    public WebhookDeliveryException(String message, Throwable cause) {
        super(message, cause);
    }
}
