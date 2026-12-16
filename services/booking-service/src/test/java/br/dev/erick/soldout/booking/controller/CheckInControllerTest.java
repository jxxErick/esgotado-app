package br.dev.erick.soldout.booking.controller;

import static br.dev.erick.soldout.booking.controller.Logins.gate;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import br.dev.erick.soldout.booking.config.SecurityConfig;
import br.dev.erick.soldout.booking.dto.CheckInEventResponse;
import br.dev.erick.soldout.booking.dto.CheckInRequest;
import br.dev.erick.soldout.booking.dto.CheckInResponse;
import br.dev.erick.soldout.booking.model.CheckInResult;
import br.dev.erick.soldout.booking.model.TicketType;
import br.dev.erick.soldout.booking.service.CheckInService;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

@WebMvcTest(CheckInController.class)
@Import(SecurityConfig.class)
class CheckInControllerTest {

    private static final UUID EVENT_ID = UUID.randomUUID();
    private static final Instant STARTS_AT = Instant.parse("2027-01-13T23:00:00Z");

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private CheckInService checkIns;

    @Test
    void answersAReadWithTheResultTheSeatAndTheFirstEntry() throws Exception {
        UUID ticketId = UUID.randomUUID();
        when(checkIns.checkIn(new CheckInRequest(EVENT_ID, "Portão A", "the-qr")))
                .thenReturn(new CheckInResponse(
                        CheckInResult.ALREADY_USED,
                        null,
                        ticketId,
                        EVENT_ID,
                        "Banda X — Turnê 2027",
                        STARTS_AT,
                        "Pista",
                        "A",
                        7,
                        TicketType.HALF,
                        Instant.parse("2027-01-13T22:31:05Z"),
                        "Portão B"));

        mockMvc.perform(post("/check-ins")
                        .with(gate())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"eventId":"%s","gate":"Portão A","code":"the-qr"}""".formatted(EVENT_ID)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.result").value("ALREADY_USED"))
                .andExpect(jsonPath("$.ticketId").value(ticketId.toString()))
                .andExpect(jsonPath("$.row").value("A"))
                .andExpect(jsonPath("$.number").value(7))
                .andExpect(jsonPath("$.ticketType").value("HALF"))
                .andExpect(jsonPath("$.checkedInAt").value("2027-01-13T22:31:05Z"))
                .andExpect(jsonPath("$.checkedInGate").value("Portão B"));
    }

    @Test
    void refusesAReadWithoutTheEventTheGateOrTheCode() throws Exception {
        mockMvc.perform(post("/check-ins")
                        .with(gate())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"gate":"  ","code":""}"""))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.fields.eventId").exists())
                .andExpect(jsonPath("$.fields.gate").exists())
                .andExpect(jsonPath("$.fields.code").exists());
        verifyNoInteractions(checkIns);
    }

    @Test
    void listsTheShowsTheGateCanWork() throws Exception {
        when(checkIns.events())
                .thenReturn(List.of(new CheckInEventResponse(
                        EVENT_ID, "Banda X — Turnê 2027", "Arena Centro", "São Paulo", STARTS_AT)));

        mockMvc.perform(get("/check-ins/events").with(gate()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].eventId").value(EVENT_ID.toString()))
                .andExpect(jsonPath("$[0].title").value("Banda X — Turnê 2027"))
                .andExpect(jsonPath("$[0].startsAt").value("2027-01-13T23:00:00Z"));
    }
}
