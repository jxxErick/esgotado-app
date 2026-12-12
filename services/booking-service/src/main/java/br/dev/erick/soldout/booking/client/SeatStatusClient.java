package br.dev.erick.soldout.booking.client;

import br.dev.erick.soldout.booking.dto.SeatsChangedMessage;

/** Tells every booking instance which seats changed. */
public interface SeatStatusClient {

    /** Fire and forget: it never throws, because a lost change only means a browser reloads its map. */
    void broadcast(SeatsChangedMessage change);
}
