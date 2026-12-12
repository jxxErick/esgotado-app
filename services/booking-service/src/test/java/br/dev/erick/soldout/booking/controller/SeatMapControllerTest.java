package br.dev.erick.soldout.booking.controller;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.request;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import br.dev.erick.soldout.booking.config.BookingProperties;
import br.dev.erick.soldout.booking.config.SecurityConfig;
import br.dev.erick.soldout.booking.dto.SeatMapResponse;
import br.dev.erick.soldout.booking.dto.SeatMapResponse.SeatState;
import br.dev.erick.soldout.booking.dto.SeatMapResponse.SectorSeats;
import br.dev.erick.soldout.booking.dto.SeatsChangedMessage;
import br.dev.erick.soldout.booking.exception.NotFoundException;
import br.dev.erick.soldout.booking.model.SeatStatus;
import br.dev.erick.soldout.booking.service.SeatMapService;
import br.dev.erick.soldout.booking.service.SeatMapStreamService;
import br.dev.erick.soldout.booking.service.SeatMapWatcher;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;

@WebMvcTest(SeatMapController.class)
@Import(SecurityConfig.class)
@EnableConfigurationProperties(BookingProperties.class)
class SeatMapControllerTest {

    private static final UUID EVENT_ID = UUID.randomUUID();
    private static final UUID SEAT_ID = UUID.randomUUID();

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private SeatMapService seatMapService;

    @MockitoBean
    private SeatMapStreamService seatMapStream;

    @Test
    void showsTheSeatMapToAnyone() throws Exception {
        when(seatMapService.seatMap(EVENT_ID))
                .thenReturn(new SeatMapResponse(
                        EVENT_ID,
                        "Banda X",
                        "Arena Centro",
                        "São Paulo",
                        Instant.parse("2027-03-20T23:00:00Z"),
                        4,
                        List.of(new SectorSeats(
                                UUID.randomUUID(),
                                "Pista",
                                new BigDecimal("180.00"),
                                0,
                                List.of(new SeatState(SEAT_ID, "A", 1, SeatStatus.HELD))))));

        mockMvc.perform(get("/events/{eventId}/seats", EVENT_ID))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.sectors[0].name").value("Pista"))
                .andExpect(jsonPath("$.sectors[0].seats[0].row").value("A"))
                .andExpect(jsonPath("$.sectors[0].seats[0].status").value("HELD"));
    }

    @Test
    void saysWhenTheEventIsNotOnSale() throws Exception {
        when(seatMapService.seatMap(EVENT_ID))
                .thenThrow(new NotFoundException("Não há vendas abertas para esse evento."));

        mockMvc.perform(get("/events/{eventId}/seats", EVENT_ID))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.detail").value("Não há vendas abertas para esse evento."));
    }

    @Test
    void streamsSeatChangesToAnyone() throws Exception {
        MvcResult result = mockMvc.perform(
                        get("/events/{eventId}/seats/stream", EVENT_ID).accept(MediaType.TEXT_EVENT_STREAM))
                .andExpect(request().asyncStarted())
                .andExpect(header().string("X-Accel-Buffering", "no"))
                .andReturn();

        ArgumentCaptor<SeatMapWatcher> watcher = ArgumentCaptor.forClass(SeatMapWatcher.class);
        verify(seatMapStream).watch(eq(EVENT_ID), watcher.capture());
        boolean sent = watcher.getValue().send(SeatsChangedMessage.of(EVENT_ID, List.of(SEAT_ID), SeatStatus.HELD));

        assertThat(sent).isTrue();
        assertThat(result.getResponse().getContentType()).startsWith(MediaType.TEXT_EVENT_STREAM_VALUE);
        assertThat(result.getResponse().getContentAsString())
                .startsWith(":keep-alive")
                .contains("event:seats-changed")
                .contains("\"seatId\":\"" + SEAT_ID + "\",\"status\":\"HELD\"");
    }

    @Test
    void refusesAStreamForAnEventNotOnSale() throws Exception {
        doThrow(new NotFoundException("Não há vendas abertas para esse evento."))
                .when(seatMapStream)
                .watch(eq(EVENT_ID), any());

        mockMvc.perform(get("/events/{eventId}/seats/stream", EVENT_ID))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.detail").value("Não há vendas abertas para esse evento."));
    }
}
