package br.dev.erick.soldout.payment.model;

import java.util.Arrays;
import java.util.Optional;

/** What a bank webhook says happened to a charge (docs/02-design.md §8). */
public enum ChargeEvent {
    PAID("charge.paid"),
    DECLINED("charge.declined"),
    CANCELLED("charge.cancelled"),
    EXPIRED("charge.expired"),
    REFUNDED("charge.refunded");

    private final String code;

    ChargeEvent(String code) {
        this.code = code;
    }

    /** Empty for a type this service does not know, which it ignores. */
    public static Optional<ChargeEvent> of(String code) {
        return Arrays.stream(values()).filter(event -> event.code.equals(code)).findFirst();
    }

    public String code() {
        return code;
    }
}
