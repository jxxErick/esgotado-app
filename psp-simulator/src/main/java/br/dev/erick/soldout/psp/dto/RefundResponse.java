package br.dev.erick.soldout.psp.dto;

import br.dev.erick.soldout.psp.model.Charge;
import br.dev.erick.soldout.psp.model.ChargeRefund;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

/** The refund of a charge; the "charge.refunded" webhook follows it. */
public record RefundResponse(UUID refundId, UUID chargeId, BigDecimal amount, Instant refundedAt) {

    public static RefundResponse of(Charge charge) {
        ChargeRefund refund = charge.getRefund();
        return new RefundResponse(refund.id(), charge.getId(), refund.amount(), refund.refundedAt());
    }
}
