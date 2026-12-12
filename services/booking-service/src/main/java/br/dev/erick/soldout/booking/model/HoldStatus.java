package br.dev.erick.soldout.booking.model;

/** ACTIVE → CONVERTED (became an order), RELEASED (the buyer let go) or EXPIRED (time ran out). */
public enum HoldStatus {
    ACTIVE,
    CONVERTED,
    RELEASED,
    EXPIRED
}
