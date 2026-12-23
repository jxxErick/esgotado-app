package br.dev.erick.soldout.booking.listener;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;

import br.dev.erick.soldout.booking.dto.SeatsChangedMessage;
import br.dev.erick.soldout.booking.service.SeatMapStreamService;
import br.dev.erick.soldout.contract.MessageContract;
import org.json.JSONException;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.skyscreamer.jsonassert.JSONAssert;
import org.skyscreamer.jsonassert.JSONCompareMode;
import tools.jackson.databind.json.JsonMapper;

class SeatStatusListenerTest {

    private final JsonMapper jsonMapper = JsonMapper.builder().build();
    private final SeatMapStreamService seatMapStream = mock(SeatMapStreamService.class);
    private final SeatStatusListener listener = new SeatStatusListener(seatMapStream, jsonMapper);

    @Test
    void passesTheWholeChangeToTheLiveMaps() throws JSONException {
        String example = MessageContract.of("SeatsChanged").example();

        listener.onSeatsChanged(example);

        ArgumentCaptor<SeatsChangedMessage> change = ArgumentCaptor.captor();
        verify(seatMapStream).broadcast(change.capture());
        JSONAssert.assertEquals(example, jsonMapper.writeValueAsString(change.getValue()), JSONCompareMode.STRICT);
    }

    @Test
    void skipsAChangeItCannotRead() {
        listener.onSeatsChanged("{\"seats\":");

        verify(seatMapStream, never()).broadcast(any());
    }
}
