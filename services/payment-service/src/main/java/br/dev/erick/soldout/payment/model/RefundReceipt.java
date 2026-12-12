package br.dev.erick.soldout.payment.model;

/** The bank took the refund; the charge.refunded webhook confirms it. */
public record RefundReceipt(String refundId) {}
