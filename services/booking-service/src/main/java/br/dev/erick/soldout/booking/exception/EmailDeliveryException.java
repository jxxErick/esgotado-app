package br.dev.erick.soldout.booking.exception;

/** The mail server did not take the e-mail. The message never carries the customer's address: it goes to the log. */
public class EmailDeliveryException extends RuntimeException {

    public EmailDeliveryException(String message, Throwable cause) {
        super(message, cause);
    }
}
