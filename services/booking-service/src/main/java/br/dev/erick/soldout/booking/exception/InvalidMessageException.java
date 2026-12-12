package br.dev.erick.soldout.booking.exception;

/** A Kafka message without the headers or body the contract promises; it goes straight to the dead letters. */
public class InvalidMessageException extends RuntimeException {

    public InvalidMessageException(String message) {
        super(message);
    }

    public InvalidMessageException(String message, Throwable cause) {
        super(message, cause);
    }
}
