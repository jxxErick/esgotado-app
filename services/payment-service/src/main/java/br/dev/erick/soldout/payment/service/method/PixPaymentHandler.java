package br.dev.erick.soldout.payment.service.method;

import br.dev.erick.soldout.payment.client.PspClient;
import br.dev.erick.soldout.payment.model.ChargeOrder;
import br.dev.erick.soldout.payment.model.CreatedCharge;
import br.dev.erick.soldout.payment.model.Payment;
import br.dev.erick.soldout.payment.model.PaymentMethod;
import org.springframework.stereotype.Component;

/**
 * A Pix code dies with the order: the bank gets the order's deadline, so a code nobody paid stops working when the
 * seats go back, even if the cancel never reaches the bank.
 */
@Component
public class PixPaymentHandler implements PaymentMethodHandler {

    private final PspClient psp;

    public PixPaymentHandler(PspClient psp) {
        this.psp = psp;
    }

    @Override
    public PaymentMethod method() {
        return PaymentMethod.PIX;
    }

    @Override
    public CreatedCharge charge(Payment payment) {
        return psp.createCharge(new ChargeOrder(
                payment.getId(),
                payment.getOrderId().toString(),
                payment.getAmount(),
                PaymentMethod.PIX,
                payment.getExpiresAt()));
    }
}
