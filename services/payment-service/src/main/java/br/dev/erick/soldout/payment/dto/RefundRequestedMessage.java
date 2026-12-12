package br.dev.erick.soldout.payment.dto;

import java.util.UUID;

/** Booking's RefundRequested: the money arrived after the order ended (RF18). */
public record RefundRequestedMessage(UUID orderId, String reason) {

    public static final String TYPE = "RefundRequested";
}
