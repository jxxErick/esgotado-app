package br.dev.erick.soldout.booking.controller;

import br.dev.erick.soldout.booking.config.BookingProperties;
import br.dev.erick.soldout.booking.dto.SeatMapResponse;
import br.dev.erick.soldout.booking.dto.SeatsChangedMessage;
import br.dev.erick.soldout.booking.service.SeatMapService;
import br.dev.erick.soldout.booking.service.SeatMapStreamService;
import br.dev.erick.soldout.booking.service.SeatMapWatcher;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.util.UUID;
import org.springframework.http.MediaType;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.servlet.mvc.method.annotation.SseEmitter;

/** The seat map and its live stream, both public (RF07, RF08). */
@RestController
@RequestMapping("/events/{eventId}/seats")
public class SeatMapController {

    private final SeatMapService seatMapService;
    private final SeatMapStreamService seatMapStream;
    private final BookingProperties properties;

    public SeatMapController(
            SeatMapService seatMapService, SeatMapStreamService seatMapStream, BookingProperties properties) {
        this.seatMapService = seatMapService;
        this.seatMapStream = seatMapStream;
        this.properties = properties;
    }

    @GetMapping
    public SeatMapResponse seatMap(@PathVariable UUID eventId) {
        return seatMapService.seatMap(eventId);
    }

    /**
     * Server-sent events named {@code seats-changed}, each a SeatsChanged. The browser opens the stream before loading
     * the map and applies what arrives in between, so no change slips through the gap.
     */
    @GetMapping(path = "/stream", produces = MediaType.TEXT_EVENT_STREAM_VALUE)
    public SseEmitter stream(@PathVariable UUID eventId, HttpServletResponse response) {
        SseEmitter emitter = new SseEmitter(properties.streamTimeout().toMillis());
        SseWatcher watcher = new SseWatcher(emitter);
        seatMapStream.watch(eventId, watcher);
        emitter.onCompletion(() -> seatMapStream.unwatch(eventId, watcher));
        emitter.onError(error -> seatMapStream.unwatch(eventId, watcher));
        emitter.onTimeout(emitter::complete);
        // nginx would otherwise hold the events in its buffer
        response.setHeader("X-Accel-Buffering", "no");
        // The first bytes go out at once, so the browser sees the stream open
        watcher.keepAlive();
        return emitter;
    }

    /** Adapts an SSE connection to what the stream service sends. */
    private record SseWatcher(SseEmitter emitter) implements SeatMapWatcher {

        @Override
        public boolean send(SeatsChangedMessage change) {
            return trySend(SseEmitter.event().name("seats-changed").data(change, MediaType.APPLICATION_JSON));
        }

        @Override
        public boolean keepAlive() {
            return trySend(SseEmitter.event().comment("keep-alive"));
        }

        @Override
        public void close() {
            emitter.complete();
        }

        private boolean trySend(SseEmitter.SseEventBuilder event) {
            try {
                emitter.send(event);
                return true;
            } catch (IOException | IllegalStateException gone) {
                return false;
            }
        }
    }
}
