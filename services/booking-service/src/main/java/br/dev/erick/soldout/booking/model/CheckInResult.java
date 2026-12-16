package br.dev.erick.soldout.booking.model;

/** The gate's answer to a QR (RF22). */
public enum CheckInResult {
    /** Never read before: it goes in now. */
    VALID,
    /** It already went in: the answer says when and through which gate. */
    ALREADY_USED,
    /** Not a ticket of ours, edited, or for another event. */
    INVALID
}
