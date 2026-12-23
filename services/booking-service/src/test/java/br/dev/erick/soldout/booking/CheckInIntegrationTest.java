package br.dev.erick.soldout.booking;

import static br.dev.erick.soldout.booking.controller.Logins.customer;
import static br.dev.erick.soldout.booking.controller.Logins.gate;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import br.dev.erick.soldout.booking.dto.CheckInRequest;
import br.dev.erick.soldout.booking.dto.CheckInResponse;
import br.dev.erick.soldout.booking.dto.CreateHoldRequest;
import br.dev.erick.soldout.booking.dto.CreateOrderRequest;
import br.dev.erick.soldout.booking.dto.EventPublishedMessage;
import br.dev.erick.soldout.booking.dto.HoldResponse;
import br.dev.erick.soldout.booking.dto.OrderResponse;
import br.dev.erick.soldout.booking.dto.PaymentApprovedMessage;
import br.dev.erick.soldout.booking.dto.TicketResponse;
import br.dev.erick.soldout.booking.model.Buyer;
import br.dev.erick.soldout.booking.model.CheckInResult;
import br.dev.erick.soldout.booking.model.EventSeat;
import br.dev.erick.soldout.booking.model.PaymentMethod;
import br.dev.erick.soldout.booking.model.Ticket;
import br.dev.erick.soldout.booking.model.TicketStatus;
import br.dev.erick.soldout.booking.model.TicketType;
import br.dev.erick.soldout.booking.repository.EventSeatRepository;
import br.dev.erick.soldout.booking.repository.TicketRepository;
import br.dev.erick.soldout.booking.service.CheckInService;
import br.dev.erick.soldout.booking.service.EventSaleService;
import br.dev.erick.soldout.booking.service.HoldService;
import br.dev.erick.soldout.booking.service.OrderService;
import br.dev.erick.soldout.booking.service.PaymentResultService;
import br.dev.erick.soldout.booking.service.TicketService;
import java.math.BigDecimal;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.CyclicBarrier;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.stream.IntStream;
import java.util.stream.Stream;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import tools.jackson.databind.json.JsonMapper;

/**
 * The gate against the real database (RF22, RF23). The tickets are bought through the services themselves; the race
 * test then has two gates read each ticket at the same instant, each in its own thread and transaction.
 */
@IntegrationTest
class CheckInIntegrationTest {

    private static final Duration ANSWER = Duration.ofSeconds(10);

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private JsonMapper jsonMapper;

    @Autowired
    private EventSaleService eventSales;

    @Autowired
    private EventSeatRepository seats;

    @Autowired
    private HoldService holds;

    @Autowired
    private OrderService orders;

    @Autowired
    private PaymentResultService paymentResults;

    @Autowired
    private TicketService tickets;

    @Autowired
    private TicketRepository ticketRows;

    @Autowired
    private CheckInService checkIns;

    @Test
    void twoGatesReadingTheSameTicketAtOnceLetItInOnlyOnce() throws Exception {
        UUID eventId = openSale(4);
        List<TicketResponse> bought = buy(UUID.randomUUID(), eventId, 4);
        ExecutorService gates = Executors.newFixedThreadPool(2);
        try {
            for (TicketResponse ticket : bought) {
                CyclicBarrier sameInstant = new CyclicBarrier(2);
                List<Future<CheckInResponse>> reads = Stream.of("Portão Norte", "Portão Sul")
                        .map(gateName -> gates.submit(() -> {
                            sameInstant.await();
                            return checkIns.checkIn(new CheckInRequest(eventId, gateName, ticket.code()));
                        }))
                        .toList();
                List<CheckInResponse> answers = new ArrayList<>();
                for (Future<CheckInResponse> read : reads) {
                    answers.add(read.get(ANSWER.toSeconds(), TimeUnit.SECONDS));
                }

                assertThat(answers)
                        .extracting(CheckInResponse::result)
                        .containsExactlyInAnyOrder(CheckInResult.VALID, CheckInResult.ALREADY_USED);
                CheckInResponse won = answerOf(answers, CheckInResult.VALID);
                CheckInResponse lost = answerOf(answers, CheckInResult.ALREADY_USED);
                // The second gate learns when and through which gate the first one let the ticket in
                assertThat(lost.checkedInGate()).isEqualTo(won.checkedInGate());
                assertThat(lost.checkedInAt()).isEqualTo(won.checkedInAt());
                assertThat(ticketRows.findById(ticket.ticketId()))
                        .get()
                        .extracting(Ticket::getStatus, Ticket::getCheckedInGate, Ticket::getCheckedInAt)
                        .containsExactly(TicketStatus.USED, won.checkedInGate(), won.checkedInAt());
            }
        } finally {
            gates.shutdownNow();
        }
    }

    @Test
    void theGateLetsATicketInOnceAndThenSaysWhenAndWhere() throws Exception {
        UUID eventId = openSale(2);
        UUID buyer = UUID.randomUUID();
        TicketResponse ticket = buy(buyer, eventId, 1).getFirst();

        mockMvc.perform(read(eventId, "Portão Norte", ticket.code()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.result").value("VALID"))
                .andExpect(jsonPath("$.sectorName").value("Pista"))
                .andExpect(jsonPath("$.row").value("A"))
                .andExpect(jsonPath("$.number").value(1))
                .andExpect(jsonPath("$.ticketType").value("FULL"))
                .andExpect(jsonPath("$.checkedInGate").value("Portão Norte"));
        mockMvc.perform(read(eventId, "Portão Sul", ticket.code()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.result").value("ALREADY_USED"))
                .andExpect(jsonPath("$.checkedInGate").value("Portão Norte"));
        // "Meus ingressos" shows that it went in
        mockMvc.perform(get("/tickets").with(customer(buyer)))
                .andExpect(jsonPath("$[0].status").value("USED"))
                .andExpect(jsonPath("$[0].checkedInAt").isNotEmpty());
    }

    @Test
    void aTicketForAnotherNightDoesNotGetInTonightButDoesOnItsOwnNight() {
        UUID tonight = openSale(2);
        UUID nextNight = openSale(2);
        TicketResponse ticket = buy(UUID.randomUUID(), nextNight, 1).getFirst();

        assertThat(checkIns.checkIn(new CheckInRequest(tonight, "Portão Norte", ticket.code())))
                .extracting(CheckInResponse::result, CheckInResponse::eventId)
                .containsExactly(CheckInResult.INVALID, nextNight);
        assertThat(checkIns.checkIn(new CheckInRequest(nextNight, "Portão Norte", ticket.code()))
                        .result())
                .isEqualTo(CheckInResult.VALID);
    }

    private UUID openSale(int seatCount) {
        UUID eventId = UUID.randomUUID();
        Map<String, Object> message = Map.of(
                "eventId",
                eventId,
                "organizerId",
                UUID.randomUUID(),
                "title",
                "Banda X — Turnê 2027",
                "venueName",
                "Arena Centro",
                "city",
                "São Paulo",
                "startsAt",
                Instant.now().plus(Duration.ofDays(100)).toString(),
                "maxSeatsPerOrder",
                4,
                "waitingRoom",
                Map.of("enabled", false, "batchSize", 50, "intervalSeconds", 10),
                "sectors",
                List.of(Map.of(
                        "sectorId",
                        UUID.randomUUID(),
                        "name",
                        "Pista",
                        "price",
                        new BigDecimal("180.00"),
                        "seats",
                        IntStream.rangeClosed(1, seatCount)
                                .mapToObj(number -> Map.of("seatId", UUID.randomUUID(), "row", "A", "number", number))
                                .toList())));
        eventSales.openSale(
                UUID.randomUUID(),
                jsonMapper.readValue(jsonMapper.writeValueAsString(message), EventPublishedMessage.class));
        return eventId;
    }

    /** Holds, orders and pays through the services themselves; the order flow test covers the same through Kafka. */
    private List<TicketResponse> buy(UUID buyer, UUID eventId, int count) {
        List<UUID> seatIds = seats.findByEventIdOrderByPosition(eventId).stream()
                .limit(count)
                .map(EventSeat::getSeatId)
                .toList();
        HoldResponse hold =
                holds.hold(buyer, UUID.randomUUID().toString(), new CreateHoldRequest(eventId, seatIds), null);
        OrderResponse order = orders.place(
                new Buyer(buyer, null),
                new CreateOrderRequest(
                        hold.holdId(),
                        seatIds.stream()
                                .map(seatId -> new CreateOrderRequest.TicketChoice(seatId, TicketType.FULL))
                                .toList(),
                        PaymentMethod.PIX,
                        null));
        paymentResults.approved(
                UUID.randomUUID(),
                new PaymentApprovedMessage(order.orderId(), UUID.randomUUID(), order.totalAmount(), Instant.now()));
        return tickets.list(buyer).stream()
                .filter(ticket -> ticket.eventId().equals(eventId))
                .toList();
    }

    private MockHttpServletRequestBuilder read(UUID eventId, String gateName, String code) {
        return post("/check-ins")
                .with(gate())
                .contentType(MediaType.APPLICATION_JSON)
                .content(jsonMapper.writeValueAsString(Map.of("eventId", eventId, "gate", gateName, "code", code)));
    }

    private static CheckInResponse answerOf(List<CheckInResponse> answers, CheckInResult result) {
        return answers.stream()
                .filter(answer -> answer.result() == result)
                .findFirst()
                .orElseThrow();
    }
}
