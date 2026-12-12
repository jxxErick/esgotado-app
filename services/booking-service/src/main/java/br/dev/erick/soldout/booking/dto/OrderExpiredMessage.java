package br.dev.erick.soldout.booking.dto;

import java.util.UUID;

/** Booking → payment: the order ran out of time, cancel its charge (RF17). */
public record OrderExpiredMessage(UUID orderId) {

    public static final String TOPIC = OrderPlacedMessage.TOPIC;
}
