package br.dev.erick.soldout.payment.client;

import br.dev.erick.soldout.payment.model.CancelOutcome;
import br.dev.erick.soldout.payment.model.ChargeOrder;
import br.dev.erick.soldout.payment.model.CreatedCharge;
import br.dev.erick.soldout.payment.model.RefundOrder;
import br.dev.erick.soldout.payment.model.RefundReceipt;

/**
 * The bank, as the payment service needs it (DIP: the services know this port, never HTTP). Each call throws
 * PspUnavailableException when the bank is down or slow, and PspRejectedException when it refuses the request itself.
 */
public interface PspClient {

    /** Idempotent by the payment id: asking again gives back the same charge. */
    CreatedCharge createCharge(ChargeOrder order);

    CancelOutcome cancelCharge(String chargeId);

    /** Idempotent by the refund id. */
    RefundReceipt refund(RefundOrder order);
}
