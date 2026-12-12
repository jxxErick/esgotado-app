package br.dev.erick.soldout.psp.exception;

/** The charge was paid: it can no longer be cancelled, only refunded (409, type charge-already-paid). */
public class ChargeAlreadyPaidException extends ConflictException {

    public ChargeAlreadyPaidException() {
        super("Essa cobrança já foi paga.");
    }
}
