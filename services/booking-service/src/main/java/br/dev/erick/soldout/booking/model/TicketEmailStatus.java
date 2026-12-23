package br.dev.erick.soldout.booking.model;

public enum TicketEmailStatus {
    QUEUED,
    SENT,
    /** Every attempt failed: the tickets are only in "Meus ingressos". */
    GAVE_UP
}
