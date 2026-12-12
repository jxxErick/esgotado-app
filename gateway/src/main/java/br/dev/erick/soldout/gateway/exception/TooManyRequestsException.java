package br.dev.erick.soldout.gateway.exception;

import java.time.Duration;

/** The user spent the tokens of a rate-limited route; the answer is a 429 telling when to try again. */
public class TooManyRequestsException extends RuntimeException {

    private final Duration retryAfter;

    public TooManyRequestsException(Duration retryAfter) {
        // An answer, not a failure: no stack trace to build on every refused request
        super("Rate limit reached", null, false, false);
        this.retryAfter = retryAfter;
    }

    public Duration retryAfter() {
        return retryAfter;
    }
}
