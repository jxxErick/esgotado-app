package br.dev.erick.soldout.booking.model;

/**
 * PENDING_PAYMENT → CONFIRMED, CANCELLED or EXPIRED. A payment that arrives after the order ended turns it into
 * REFUND_PENDING → REFUNDED (docs/02-design.md §7.3).
 */
public enum OrderStatus {
    PENDING_PAYMENT,
    CONFIRMED,
    CANCELLED,
    EXPIRED,
    REFUND_PENDING,
    REFUNDED;

    public boolean canMoveTo(OrderStatus next) {
        return switch (this) {
            case PENDING_PAYMENT -> next == CONFIRMED || next == CANCELLED || next == EXPIRED;
            case CANCELLED, EXPIRED -> next == REFUND_PENDING;
            case REFUND_PENDING -> next == REFUNDED;
            case CONFIRMED, REFUNDED -> false;
        };
    }
}
