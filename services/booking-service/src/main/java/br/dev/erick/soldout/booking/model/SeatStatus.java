package br.dev.erick.soldout.booking.model;

/** AVAILABLE ⇄ HELD → SOLD (docs/02-design.md §7.3). */
public enum SeatStatus {
    AVAILABLE,
    HELD,
    SOLD
}
