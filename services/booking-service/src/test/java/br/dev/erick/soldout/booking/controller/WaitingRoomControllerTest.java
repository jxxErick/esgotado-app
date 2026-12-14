package br.dev.erick.soldout.booking.controller;

import static br.dev.erick.soldout.booking.controller.Logins.customer;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import br.dev.erick.soldout.booking.config.SecurityConfig;
import br.dev.erick.soldout.booking.dto.WaitingRoomResponse;
import br.dev.erick.soldout.booking.exception.NotFoundException;
import br.dev.erick.soldout.booking.service.WaitingRoomService;
import java.time.Duration;
import java.time.Instant;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

@WebMvcTest(WaitingRoomController.class)
@Import(SecurityConfig.class)
class WaitingRoomControllerTest {

    private static final UUID CUSTOMER = UUID.randomUUID();
    private static final UUID EVENT_ID = UUID.randomUUID();

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private WaitingRoomService waitingRoom;

    @Test
    void joiningShowsThePlaceInLineAndWhenToAskAgain() throws Exception {
        when(waitingRoom.join(EVENT_ID, CUSTOMER))
                .thenReturn(WaitingRoomResponse.waiting(EVENT_ID, 3, Duration.ofSeconds(25), Duration.ofSeconds(5)));

        mockMvc.perform(post("/waiting-room/{eventId}/join", EVENT_ID).with(customer(CUSTOMER)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.eventId").value(EVENT_ID.toString()))
                .andExpect(jsonPath("$.state").value("WAITING"))
                .andExpect(jsonPath("$.position").value(3))
                .andExpect(jsonPath("$.estimatedWaitSeconds").value(25))
                .andExpect(jsonPath("$.retryAfterSeconds").value(5));
    }

    @Test
    void showsThePassOnceTheCustomerIsLetIn() throws Exception {
        when(waitingRoom.status(EVENT_ID, CUSTOMER))
                .thenReturn(WaitingRoomResponse.admitted(
                        EVENT_ID, "pass-from-the-line", Instant.parse("2026-12-10T15:15:00Z")));

        mockMvc.perform(get("/waiting-room/{eventId}", EVENT_ID).with(customer(CUSTOMER)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.state").value("ADMITTED"))
                .andExpect(jsonPath("$.pass").value("pass-from-the-line"))
                .andExpect(jsonPath("$.passExpiresAt").value("2026-12-10T15:15:00Z"));
    }

    @Test
    void outsideTheLineIsANotFoundProblem() throws Exception {
        when(waitingRoom.status(EVENT_ID, CUSTOMER))
                .thenThrow(new NotFoundException("Você não está na fila deste evento."));

        mockMvc.perform(get("/waiting-room/{eventId}", EVENT_ID).with(customer(CUSTOMER)))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.detail").value("Você não está na fila deste evento."));
    }
}
