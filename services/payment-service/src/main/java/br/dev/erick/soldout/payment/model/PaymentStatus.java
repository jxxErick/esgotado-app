package br.dev.erick.soldout.payment.model;

/**
 * PENDING (the bank has no charge yet) → AWAITING_PAYMENT → APPROVED → REFUNDED; or DECLINED, CANCELLED, EXPIRED. The
 * money always wins: a charge paid after the payment was cancelled or expired is still APPROVED, and booking asks for
 * the refund (docs/02-design.md §7.2).
 */
public enum PaymentStatus {
    PENDING,
    AWAITING_PAYMENT,
    APPROVED,
    DECLINED,
    CANCELLED,
    EXPIRED,
    REFUNDED;

    public boolean canMoveTo(PaymentStatus next) {
        return switch (this) {
            case PENDING -> next != PENDING && next != REFUNDED;
            case AWAITING_PAYMENT -> next == APPROVED || next == DECLINED || next == CANCELLED || next == EXPIRED;
            case CANCELLED, EXPIRED -> next == APPROVED;
            case APPROVED -> next == REFUNDED;
            case DECLINED, REFUNDED -> false;
        };
    }
}
