package br.dev.erick.soldout.booking.listener;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;

import br.dev.erick.soldout.booking.dto.SeatsChangedMessage;
import br.dev.erick.soldout.booking.model.SeatStatus;
import br.dev.erick.soldout.booking.service.SeatMapStreamService;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.json.JsonMapper;

class SeatStatusListenerTest {

    private final SeatMapStreamService seatMapStream = mock(SeatMapStreamService.class);
    private final SeatStatusListener listener =
            new SeatStatusListener(seatMapStream, JsonMapper.builder().build());

    @Test
    void passesTheChangeToTheLiveMaps() {
        UUID eventId = UUID.randomUUID();
        UUID seatId = UUID.randomUUID();

        listener.onSeatsChanged("""
                {"eventId":"%s","seats":[{"seatId":"%s","status":"SOLD"}]}""".formatted(eventId, seatId));

        verify(seatMapStream).broadcast(SeatsChangedMessage.of(eventId, List.of(seatId), SeatStatus.SOLD));
    }

    @Test
    void skipsAChangeItCannotRead() {
        listener.onSeatsChanged("{\"seats\":");

        verify(seatMapStream, never()).broadcast(any());
    }
}
