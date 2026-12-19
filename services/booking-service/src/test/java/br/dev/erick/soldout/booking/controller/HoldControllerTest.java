package br.dev.erick.soldout.booking.controller;

import static br.dev.erick.soldout.booking.controller.Logins.customer;
import static br.dev.erick.soldout.booking.controller.Logins.organizer;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.ArgumentMatchers.isNull;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import br.dev.erick.soldout.booking.config.SecurityConfig;
import br.dev.erick.soldout.booking.dto.CreateHoldRequest;
import br.dev.erick.soldout.booking.dto.HoldResponse;
import br.dev.erick.soldout.booking.dto.HoldResponse.HeldSeat;
import br.dev.erick.soldout.booking.dto.HoldResponse.TicketOption;
import br.dev.erick.soldout.booking.exception.ActiveHoldException;
import br.dev.erick.soldout.booking.exception.QueuePassException;
import br.dev.erick.soldout.booking.exception.SeatUnavailableException;
import br.dev.erick.soldout.booking.model.HoldStatus;
import br.dev.erick.soldout.booking.model.TicketType;
import br.dev.erick.soldout.booking.service.HoldService;
import java.math.BigDecimal;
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
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;

@WebMvcTest(HoldController.class)
@Import(SecurityConfig.class)
class HoldControllerTest {

    private static final UUID CUSTOMER = UUID.randomUUID();
    private static final UUID EVENT_ID = UUID.randomUUID();
    private static final UUID SEAT_ID = UUID.randomUUID();
    private static final UUID HOLD_ID = UUID.randomUUID();
    private static final String KEY = "c2d6a7e0-5b8f-4f39-9d0e-0b7c4b3f8a11";

    private static final HoldResponse HOLD = new HoldResponse(
            HOLD_ID,
            EVENT_ID,
            HoldStatus.ACTIVE,
            Instant.parse("2026-12-10T15:10:00Z"),
            List.of(new HeldSeat(
                    SEAT_ID,
                    "Pista",
                    "A",
                    1,
                    new BigDecimal("180.00"),
                    List.of(
                            new TicketOption(
                                    TicketType.FULL,
                                    new BigDecimal("180.00"),
                                    new BigDecimal("18.00"),
                                    new BigDecimal("198.00")),
                            new TicketOption(
                                    TicketType.HALF,
                                    new BigDecimal("90.00"),
                                    new BigDecimal("9.00"),
                                    new BigDecimal("99.00"))))),
            new BigDecimal("180.00"),
            null);

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private HoldService holdService;

    @Test
    void holdsSeatsForTheCustomerInTheToken() throws Exception {
        when(holdService.hold(eq(CUSTOMER), eq(KEY), any(CreateHoldRequest.class), isNull()))
                .thenReturn(HOLD);

        mockMvc.perform(holdRequest().header("Idempotency-Key", KEY).with(customer(CUSTOMER)))
                .andExpect(status().isCreated())
                .andExpect(header().string("Location", "/holds/" + HOLD_ID))
                .andExpect(jsonPath("$.status").value("ACTIVE"))
                .andExpect(jsonPath("$.expiresAt").value("2026-12-10T15:10:00Z"))
                .andExpect(jsonPath("$.seats[0].sectorName").value("Pista"))
                .andExpect(jsonPath("$.seats[0].options[1].type").value("HALF"))
                .andExpect(jsonPath("$.seats[0].options[1].total").value(99.00))
                .andExpect(jsonPath("$.total").value(180.00));
        verify(holdService).hold(CUSTOMER, KEY, new CreateHoldRequest(EVENT_ID, List.of(SEAT_ID)), null);
    }

    @Test
    void asksForTheIdempotencyKey() throws Exception {
        mockMvc.perform(holdRequest().with(customer(CUSTOMER)))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.type").value("urn:soldout:problem:missing-header"))
                .andExpect(jsonPath("$.detail").value("Envie o cabeçalho Idempotency-Key."));
        verifyNoInteractions(holdService);
    }

    @Test
    void asksForTheEventAndAtLeastOneSeat() throws Exception {
        mockMvc.perform(post("/holds")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"seatIds\":[]}")
                        .header("Idempotency-Key", KEY)
                        .with(customer(CUSTOMER)))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.fields.eventId").exists())
                .andExpect(jsonPath("$.fields.seatIds").exists());
        verifyNoInteractions(holdService);
    }

    @Test
    void onlyCustomersHoldSeats() throws Exception {
        mockMvc.perform(holdRequest().header("Idempotency-Key", KEY))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.title").value("Não autenticado"));
        mockMvc.perform(holdRequest().header("Idempotency-Key", KEY).with(organizer()))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.title").value("Acesso negado"));
        verifyNoInteractions(holdService);
    }

    @Test
    void tellsWhichHoldTheCustomerAlreadyHas() throws Exception {
        UUID existing = UUID.randomUUID();
        when(holdService.hold(any(), anyString(), any(), any())).thenThrow(new ActiveHoldException(existing));

        mockMvc.perform(holdRequest().header("Idempotency-Key", KEY).with(customer(CUSTOMER)))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.type").value("urn:soldout:problem:active-hold"))
                .andExpect(jsonPath("$.holdId").value(existing.toString()));
    }

    @Test
    void saysWhenSomeoneElseGotASeatFirst() throws Exception {
        when(holdService.hold(any(), anyString(), any(), any())).thenThrow(new SeatUnavailableException());

        mockMvc.perform(holdRequest().header("Idempotency-Key", KEY).with(customer(CUSTOMER)))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.type").value("urn:soldout:problem:seat-unavailable"))
                .andExpect(jsonPath("$.detail")
                        .value("Alguém acabou de segurar um dos assentos escolhidos. Escolha outros."));
    }

    @Test
    void handsTheQueuePassOnAndSaysWhyItWasRefused() throws Exception {
        when(holdService.hold(any(), anyString(), any(), eq("pass-from-the-line")))
                .thenThrow(QueuePassException.expired());

        mockMvc.perform(holdRequest()
                        .header("Idempotency-Key", KEY)
                        .header("X-Queue-Pass", "pass-from-the-line")
                        .with(customer(CUSTOMER)))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.type").value("urn:soldout:problem:queue-pass"))
                .andExpect(jsonPath("$.title").value("Fila virtual"))
                .andExpect(jsonPath("$.detail").value("Seu passe da fila venceu. Entre na sala de espera de novo."));
        verify(holdService)
                .hold(CUSTOMER, KEY, new CreateHoldRequest(EVENT_ID, List.of(SEAT_ID)), "pass-from-the-line");
    }

    @Test
    void showsAndReleasesTheCustomersHold() throws Exception {
        when(holdService.get(HOLD_ID, CUSTOMER, null)).thenReturn(HOLD);

        mockMvc.perform(get("/holds/{holdId}", HOLD_ID).with(customer(CUSTOMER)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.holdId").value(HOLD_ID.toString()));
        mockMvc.perform(delete("/holds/{holdId}", HOLD_ID).with(customer(CUSTOMER)))
                .andExpect(status().isNoContent());
        verify(holdService).release(HOLD_ID, CUSTOMER);
    }

    @Test
    void passesTheCouponTheBuyerTypedToThePrices() throws Exception {
        when(holdService.get(HOLD_ID, CUSTOMER, "ESGOTADO10")).thenReturn(HOLD);

        mockMvc.perform(get("/holds/{holdId}", HOLD_ID)
                        .queryParam("coupon", "ESGOTADO10")
                        .with(customer(CUSTOMER)))
                .andExpect(status().isOk());
        verify(holdService).get(HOLD_ID, CUSTOMER, "ESGOTADO10");
    }

    @Test
    void refusesACouponLongerThanAnyCode() throws Exception {
        mockMvc.perform(get("/holds/{holdId}", HOLD_ID)
                        .queryParam("coupon", "X".repeat(41))
                        .with(customer(CUSTOMER)))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.fields.coupon").exists());
        verifyNoInteractions(holdService);
    }

    private static MockHttpServletRequestBuilder holdRequest() {
        return post("/holds")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"eventId\":\"%s\",\"seatIds\":[\"%s\"]}".formatted(EVENT_ID, SEAT_ID));
    }
}
