package br.dev.erick.soldout.psp.model;

/** PENDING until paid, declined, cancelled or expired; only a paid charge can be refunded. */
public enum ChargeStatus {
    PENDING,
    PAID,
    DECLINED,
    CANCELLED,
    EXPIRED,
    REFUNDED
}
