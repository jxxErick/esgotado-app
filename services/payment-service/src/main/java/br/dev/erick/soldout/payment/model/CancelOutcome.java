package br.dev.erick.soldout.payment.model;

/** What the bank says when asked to cancel a charge. */
public enum CancelOutcome {
    /** Cancelled now, or by an earlier request. */
    CANCELLED,
    /** Too late: the payer already paid, and the charge.paid webhook decides. */
    ALREADY_PAID,
    /** It had already closed some other way, such as expiring. */
    ALREADY_CLOSED
}
