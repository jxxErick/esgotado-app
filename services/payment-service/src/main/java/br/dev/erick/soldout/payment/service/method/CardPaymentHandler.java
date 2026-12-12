package br.dev.erick.soldout.payment.service.method;

import br.dev.erick.soldout.payment.client.PspClient;
import br.dev.erick.soldout.payment.model.ChargeOrder;
import br.dev.erick.soldout.payment.model.CreatedCharge;
import br.dev.erick.soldout.payment.model.Payment;
import br.dev.erick.soldout.payment.model.PaymentMethod;
import org.springframework.stereotype.Component;

/** The bank answers a card by itself in a moment, through the webhook: no deadline to send, no code to show. */
@Component
public class CardPaymentHandler implements PaymentMethodHandler {

    private final PspClient psp;

    public CardPaymentHandler(PspClient psp) {
        this.psp = psp;
    }

    @Override
    public PaymentMethod method() {
        return PaymentMethod.CARD;
    }

    @Override
    public CreatedCharge charge(Payment payment) {
        return psp.createCharge(new ChargeOrder(
                payment.getId(), payment.getOrderId().toString(), payment.getAmount(), PaymentMethod.CARD, null));
    }
}
