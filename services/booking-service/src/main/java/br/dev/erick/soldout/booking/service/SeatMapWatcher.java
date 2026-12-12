package br.dev.erick.soldout.booking.service;

import br.dev.erick.soldout.booking.dto.SeatsChangedMessage;

/**
 * Someone watching an event's seat map live. The web layer adapts its SSE connection to this, so the service sends
 * changes without knowing about HTTP.
 */
public interface SeatMapWatcher {

    /** @return false when the connection is gone and the watcher can be dropped */
    boolean send(SeatsChangedMessage change);

    /** Sends something small, so proxies keep an idle connection open. @return false when the connection is gone */
    boolean keepAlive();

    /** Ends the connection; the browser reconnects, to this instance or another. */
    void close();
}
