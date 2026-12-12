package br.dev.erick.soldout.payment.dto;

import java.util.UUID;

/** Booking's OrderExpired: the order ran out of time, so its charge is cancelled at the bank (RF17). */
public record OrderExpiredMessage(UUID orderId) {

    public static final String TYPE = "OrderExpired";
}
