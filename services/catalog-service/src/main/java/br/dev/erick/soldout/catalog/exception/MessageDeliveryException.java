package br.dev.erick.soldout.catalog.exception;

/** The broker did not confirm the messages in time; the relay tries again in the next round. */
public class MessageDeliveryException extends RuntimeException {

    public MessageDeliveryException(String message, Throwable cause) {
        super(message, cause);
    }
}
