package br.dev.erick.soldout.payment.exception;

/** The request is well formed but breaks a business rule (422). The message is the pt-BR detail. */
public class BusinessRuleException extends RuntimeException {

    public BusinessRuleException(String detail) {
        super(detail);
    }
}
