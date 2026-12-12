package br.dev.erick.soldout.payment.model;

/** REQUESTED until the bank confirms it with the charge.refunded webhook. */
public enum RefundStatus {
    REQUESTED,
    COMPLETED
}
