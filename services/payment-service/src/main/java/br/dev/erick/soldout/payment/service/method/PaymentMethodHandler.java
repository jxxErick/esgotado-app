package br.dev.erick.soldout.payment.service.method;

import br.dev.erick.soldout.payment.model.CreatedCharge;
import br.dev.erick.soldout.payment.model.Payment;
import br.dev.erick.soldout.payment.model.PaymentMethod;

/**
 * One way to pay (RF13, RF14). A new method is a new handler: ChargeService picks it by the payment's method and does
 * not change (OCP).
 */
public interface PaymentMethodHandler {

    PaymentMethod method();

    /** Asks the bank for the charge. Runs outside any transaction; the bank's errors go up as they are. */
    CreatedCharge charge(Payment payment);
}
