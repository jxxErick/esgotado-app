package br.dev.erick.soldout.booking;

import static br.dev.erick.soldout.booking.controller.Logins.customer;
import static br.dev.erick.soldout.booking.controller.Logins.organizer;
import static java.nio.charset.StandardCharsets.UTF_8;
import static org.assertj.core.api.Assertions.assertThat;
import static org.awaitility.Awaitility.await;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import br.dev.erick.soldout.booking.dto.EventPublishedMessage;
import br.dev.erick.soldout.booking.model.EventSeat;
import br.dev.erick.soldout.booking.model.Hold;
import br.dev.erick.soldout.booking.model.HoldStatus;
import br.dev.erick.soldout.booking.model.SeatStatus;
import br.dev.erick.soldout.booking.model.TicketClaims;
import br.dev.erick.soldout.booking.repository.EventSeatRepository;
import br.dev.erick.soldout.booking.repository.HoldRepository;
import br.dev.erick.soldout.booking.service.EventSaleService;
import br.dev.erick.soldout.booking.service.HoldExpirationService;
import br.dev.erick.soldout.booking.service.QrImages;
import br.dev.erick.soldout.booking.service.TicketEmailService;
import br.dev.erick.soldout.booking.service.TicketVerifier;
import com.jayway.jsonpath.JsonPath;
import java.math.BigDecimal;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.IntStream;
import org.apache.kafka.clients.consumer.Consumer;
import org.apache.kafka.clients.consumer.ConsumerRecord;
import org.apache.kafka.clients.producer.ProducerRecord;
import org.apache.kafka.common.TopicPartition;
import org.apache.kafka.common.header.Header;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.kafka.core.ConsumerFactory;
import org.springframework.kafka.core.KafkaTemplate;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.web.client.RestClient;
import org.testcontainers.containers.GenericContainer;
import tools.jackson.databind.json.JsonMapper;

/** The order's side of the saga, with the payment service played by hand on Kafka (T3.2, T3.5, T3.6). */
@IntegrationTest
class OrderFlowIntegrationTest {

    private static final Duration WAIT = Duration.ofSeconds(20);

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private KafkaTemplate<String, String> kafkaTemplate;

    @Autowired
    private ConsumerFactory<String, String> consumerFactory;

    @Autowired
    private JsonMapper jsonMapper;

    @Autowired
    private EventSaleService eventSales;

    @Autowired
    private EventSeatRepository seats;

    @Autowired
    private HoldRepository holds;

    @Autowired
    private HoldExpirationService holdExpiration;

    @Autowired
    private TicketVerifier ticketVerifier;

    @Autowired
    private TicketEmailService ticketEmails;

    @Autowired
    @Qualifier("mailpitContainer")
    private GenericContainer<?> mailpit;

    @Autowired
    private JdbcTemplate jdbc;

    @Test
    void aPaymentInTimeConfirmsTheOrderSellsTheSeatsAndIssuesSignedTickets() throws Exception {
        UUID eventId = openSale();
        UUID buyer = UUID.randomUUID();
        List<UUID> pair = seatIdsOf(eventId).subList(0, 2);
        String holdId = hold(buyer, eventId, pair);

        String orderId = placeOrder(buyer, holdId, pair, "PIX");
        // The same hold again gives back the same order; the seats now follow the order, not the hold
        mockMvc.perform(orderRequest(buyer, holdId, pair, "PIX"))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.orderId").value(orderId));
        mockMvc.perform(delete("/holds/{holdId}", holdId).with(customer(buyer)))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.detail").value("Essa reserva já virou um pedido."));

        ConsumerRecord<String, String> placed = awaitOrderEvent(orderId, "OrderPlaced");
        assertThat(JsonPath.<Double>read(placed.value(), "$.amount")).isEqualTo(297.0);
        assertThat(JsonPath.<String>read(placed.value(), "$.paymentMethod")).isEqualTo("PIX");
        assertThat(JsonPath.<String>read(placed.value(), "$.customerId")).isEqualTo(buyer.toString());

        publishPaymentResult(orderId, "PaymentApproved", """
                {"orderId":"%s","paymentId":"%s","amount":297.00,"approvedAt":"%s"}
                """.formatted(orderId, UUID.randomUUID(), Instant.now()));

        awaitOrderStatus(buyer, orderId, "CONFIRMED");
        assertThat(holds.findById(UUID.fromString(holdId)))
                .get()
                .extracting(Hold::getStatus)
                .isEqualTo(HoldStatus.CONVERTED);
        assertThat(seats.findByEventIdOrderByPosition(eventId).subList(0, 2))
                .extracting(EventSeat::getStatus)
                .containsOnly(SeatStatus.SOLD);
        String tickets = mockMvc.perform(get("/tickets").with(customer(buyer)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(2))
                .andExpect(jsonPath("$[0].row").value("A"))
                .andExpect(jsonPath("$[0].number").value(1))
                .andExpect(jsonPath("$[0].ticketType").value("FULL"))
                .andExpect(jsonPath("$[1].ticketType").value("HALF"))
                .andReturn()
                .getResponse()
                .getContentAsString();
        String ticketId = JsonPath.read(tickets, "$[0].ticketId");
        String code = JsonPath.read(tickets, "$[0].code");
        assertThat(ticketVerifier.verify(code)).contains(new TicketClaims(UUID.fromString(ticketId), eventId));
    }

    /** From the payment to the mailbox, and from the mailbox to the gate: the QR in the e-mail is the ticket's own. */
    @Test
    void thePaidOrdersTicketsArriveByEmailOnce() throws Exception {
        UUID eventId = openSale();
        UUID buyer = UUID.randomUUID();
        String address = "cliente-" + buyer + "@example.com";
        List<UUID> pair = seatIdsOf(eventId).subList(0, 2);
        String holdId = hold(buyer, eventId, pair);
        String order = mockMvc.perform(orderRequest(buyer, holdId, pair, "PIX").with(customer(buyer, address, true)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.ticketEmail").value(address))
                .andReturn()
                .getResponse()
                .getContentAsString();
        String orderId = JsonPath.read(order, "$.orderId");
        ticketEmails.sendDue();
        assertThat(emailIdsTo(address)).as("before the payment").isEmpty();

        publishPaymentResult(orderId, "PaymentApproved", """
                {"orderId":"%s","paymentId":"%s","amount":297.00,"approvedAt":"%s"}
                """.formatted(orderId, UUID.randomUUID(), Instant.now()));
        awaitOrderStatus(buyer, orderId, "CONFIRMED");
        ticketEmails.sendDue();
        ticketEmails.sendDue();

        List<String> emailIds = emailIdsTo(address);
        assertThat(emailIds).hasSize(1);
        String email = inbox().get()
                .uri("/api/v1/message/{id}", emailIds.getFirst())
                .retrieve()
                .body(String.class);
        assertThat(JsonPath.<String>read(email, "$.Subject")).isEqualTo("Seus ingressos: Banda X — Turnê 2027");
        assertThat(JsonPath.<String>read(email, "$.Text")).contains("Pista, fileira A, assento 1 (inteira)");
        assertThat(JsonPath.<List<String>>read(email, "$.Inline[*].ContentID")).containsExactly("ticket-0", "ticket-1");
        byte[] qrCode = inbox().get()
                .uri(
                        "/api/v1/message/{id}/part/{part}",
                        emailIds.getFirst(),
                        JsonPath.<String>read(email, "$.Inline[0].PartID"))
                .retrieve()
                .body(byte[].class);
        assertThat(ticketVerifier.verify(QrImages.read(qrCode)))
                .get()
                .extracting(TicketClaims::eventId)
                .isEqualTo(eventId);
        mockMvc.perform(get("/tickets").with(customer(buyer)))
                .andExpect(jsonPath("$[0].code").value(QrImages.read(qrCode)));
    }

    @Test
    void anUnpaidOrderExpiresWithItsHoldAndALatePaymentGoesBack() throws Exception {
        UUID eventId = openSale();
        UUID buyer = UUID.randomUUID();
        List<UUID> pair = seatIdsOf(eventId).subList(0, 2);
        String holdId = hold(buyer, eventId, pair);
        String orderId = placeOrder(buyer, holdId, pair, "PIX");

        // The hold's minutes run out; the job finds it on its next round
        jdbc.update("update hold set expires_at = now() - interval '1 second' where id = ?", UUID.fromString(holdId));
        holdExpiration.expireDue();

        awaitOrderStatus(buyer, orderId, "EXPIRED");
        awaitOrderEvent(orderId, "OrderExpired");
        assertThat(seats.findByEventIdOrderByPosition(eventId).subList(0, 2))
                .extracting(EventSeat::getStatus)
                .containsOnly(SeatStatus.AVAILABLE);

        publishPaymentResult(orderId, "PaymentApproved", """
                {"orderId":"%s","paymentId":"%s","amount":297.00,"approvedAt":"%s"}
                """.formatted(orderId, UUID.randomUUID(), Instant.now()));

        awaitOrderStatus(buyer, orderId, "REFUND_PENDING");
        ConsumerRecord<String, String> refund = awaitOrderEvent(orderId, "RefundRequested");
        assertThat(JsonPath.<String>read(refund.value(), "$.reason")).isEqualTo("ORDER_EXPIRED");
        // Nothing was sold: the seats stay on sale
        assertThat(seats.findByEventIdOrderByPosition(eventId).subList(0, 2))
                .extracting(EventSeat::getStatus)
                .containsOnly(SeatStatus.AVAILABLE);

        publishPaymentResult(orderId, "PaymentRefunded", """
                {"orderId":"%s","paymentId":"%s","amount":297.00,"refundedAt":"%s"}
                """.formatted(orderId, UUID.randomUUID(), Instant.now()));

        awaitOrderStatus(buyer, orderId, "REFUNDED");
        mockMvc.perform(get("/tickets").with(customer(buyer)))
                .andExpect(jsonPath("$.length()").value(0));
    }

    @Test
    void aDeclinedCardCancelsTheOrderAndPutsTheSeatsBackOnSale() throws Exception {
        UUID eventId = openSale();
        UUID buyer = UUID.randomUUID();
        List<UUID> pair = seatIdsOf(eventId).subList(0, 2);
        String holdId = hold(buyer, eventId, pair);
        String orderId = placeOrder(buyer, holdId, pair, "CARD");

        publishPaymentResult(orderId, "PaymentDeclined", """
                {"orderId":"%s","paymentId":"%s","reason":"CARD_DECLINED"}
                """.formatted(orderId, UUID.randomUUID()));

        awaitOrderStatus(buyer, orderId, "CANCELLED");
        assertThat(holds.findById(UUID.fromString(holdId)))
                .get()
                .extracting(Hold::getStatus)
                .isEqualTo(HoldStatus.RELEASED);
        assertThat(seats.findByEventIdOrderByPosition(eventId).subList(0, 2))
                .extracting(EventSeat::getStatus)
                .containsOnly(SeatStatus.AVAILABLE);
    }

    @Test
    void aCouponPricesTheOrderAndItsUseComesBackWhenTheCardIsDeclined() throws Exception {
        UUID organizer = UUID.randomUUID();
        UUID eventId = openSale(organizer);
        mockMvc.perform(post("/events/{eventId}/coupons", eventId)
                        .with(organizer(organizer))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"code":"esgotado10","percentOff":10,"maxUses":1}
                                """))
                .andExpect(status().isCreated());
        UUID buyer = UUID.randomUUID();
        List<UUID> pair = seatIdsOf(eventId).subList(0, 2);
        String holdId = hold(buyer, eventId, pair);

        // The checkout's prices: the inteira of 180 less 10% is 162, plus a fee of 16.20
        mockMvc.perform(get("/holds/{holdId}", holdId)
                        .queryParam("coupon", "Esgotado10")
                        .with(customer(buyer)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.coupon.code").value("ESGOTADO10"))
                .andExpect(jsonPath("$.seats[0].options[0].total").value(178.2));
        String body = jsonMapper.writeValueAsString(Map.of(
                "holdId",
                holdId,
                "tickets",
                List.of(Map.of("seatId", pair.get(0), "type", "FULL"), Map.of("seatId", pair.get(1), "type", "HALF")),
                "paymentMethod",
                "CARD",
                "couponCode",
                "ESGOTADO10"));
        String order = mockMvc.perform(post("/orders")
                        .with(customer(buyer))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(body))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.couponCode").value("ESGOTADO10"))
                // 162 + 16.20 for the inteira, 81 + 8.10 for the meia
                .andExpect(jsonPath("$.totalAmount").value(267.3))
                .andReturn()
                .getResponse()
                .getContentAsString();
        String orderId = JsonPath.read(order, "$.orderId");
        assertThat(couponUsesTaken(organizer, eventId)).isEqualTo(1);

        // The only use is taken: another buyer sees the coupon has none left
        UUID other = UUID.randomUUID();
        String otherHold = hold(other, eventId, seatIdsOf(eventId).subList(2, 3));
        mockMvc.perform(get("/holds/{holdId}", otherHold)
                        .queryParam("coupon", "ESGOTADO10")
                        .with(customer(other)))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.detail").value("O cupom ESGOTADO10 já foi usado todas as vezes."));

        publishPaymentResult(orderId, "PaymentDeclined", """
                {"orderId":"%s","paymentId":"%s","reason":"CARD_DECLINED"}
                """.formatted(orderId, UUID.randomUUID()));

        awaitOrderStatus(buyer, orderId, "CANCELLED");
        assertThat(couponUsesTaken(organizer, eventId)).isZero();
    }

    private int couponUsesTaken(UUID organizer, UUID eventId) throws Exception {
        String coupons = mockMvc.perform(
                        get("/events/{eventId}/coupons", eventId).with(organizer(organizer)))
                .andExpect(status().isOk())
                .andReturn()
                .getResponse()
                .getContentAsString();
        return JsonPath.read(coupons, "$[0].used");
    }

    private UUID openSale() {
        return openSale(UUID.randomUUID());
    }

    private UUID openSale(UUID organizerId) {
        UUID eventId = UUID.randomUUID();
        Map<String, Object> message = Map.of(
                "eventId",
                eventId,
                "organizerId",
                organizerId,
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
                        IntStream.rangeClosed(1, 3)
                                .mapToObj(number -> Map.of("seatId", UUID.randomUUID(), "row", "A", "number", number))
                                .toList())));
        eventSales.openSale(
                UUID.randomUUID(),
                jsonMapper.readValue(jsonMapper.writeValueAsString(message), EventPublishedMessage.class));
        return eventId;
    }

    @Test
    void theOrganizersPanelCountsTheSeatsAndTheMoneyOfThePaidOrders() throws Exception {
        UUID organizerId = UUID.randomUUID();
        UUID eventId = openSale(organizerId);
        List<UUID> seatIds = seatIdsOf(eventId);
        UUID buyer = UUID.randomUUID();
        List<UUID> pair = seatIds.subList(0, 2);
        String orderId = placeOrder(buyer, hold(buyer, eventId, pair), pair, "PIX");
        publishPaymentResult(orderId, "PaymentApproved", """
                {"orderId":"%s","paymentId":"%s","amount":297.00,"approvedAt":"%s"}
                """.formatted(orderId, UUID.randomUUID(), Instant.now()));
        awaitOrderStatus(buyer, orderId, "CONFIRMED");
        hold(UUID.randomUUID(), eventId, seatIds.subList(2, 3));

        // One inteira (180 + 18) and one meia (90 + 9) paid; the third seat is only held
        mockMvc.perform(get("/events/{eventId}/sales", eventId).with(organizer(organizerId)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.seats.total").value(3))
                .andExpect(jsonPath("$.seats.sold").value(2))
                .andExpect(jsonPath("$.seats.held").value(1))
                .andExpect(jsonPath("$.seats.available").value(0))
                .andExpect(jsonPath("$.confirmedOrders").value(1))
                .andExpect(jsonPath("$.ticketsSold").value(2))
                .andExpect(jsonPath("$.halfPriceTickets").value(1))
                .andExpect(jsonPath("$.ticketRevenue").value(270.0))
                .andExpect(jsonPath("$.serviceFees").value(27.0))
                .andExpect(jsonPath("$.sectors[0].name").value("Pista"))
                .andExpect(jsonPath("$.sectors[0].seats.sold").value(2));
        mockMvc.perform(get("/events/{eventId}/sales", eventId).with(organizer(UUID.randomUUID())))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.detail").value("Esse evento é de outro organizador."));
    }

    private List<UUID> seatIdsOf(UUID eventId) {
        return seats.findByEventIdOrderByPosition(eventId).stream()
                .map(EventSeat::getSeatId)
                .toList();
    }

    private String hold(UUID buyer, UUID eventId, List<UUID> seatIds) throws Exception {
        String body = mockMvc.perform(post("/holds")
                        .with(customer(buyer))
                        .header("Idempotency-Key", UUID.randomUUID().toString())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(jsonMapper.writeValueAsString(Map.of("eventId", eventId, "seatIds", seatIds))))
                .andExpect(status().isCreated())
                .andReturn()
                .getResponse()
                .getContentAsString();
        return JsonPath.read(body, "$.holdId");
    }

    /** The first seat as inteira, the second as meia: 180 + 18 and 90 + 9. */
    private String placeOrder(UUID buyer, String holdId, List<UUID> pair, String paymentMethod) throws Exception {
        String body = mockMvc.perform(orderRequest(buyer, holdId, pair, paymentMethod))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.status").value("PENDING_PAYMENT"))
                .andExpect(jsonPath("$.totalAmount").value(297.0))
                .andReturn()
                .getResponse()
                .getContentAsString();
        return JsonPath.read(body, "$.orderId");
    }

    private MockHttpServletRequestBuilder orderRequest(
            UUID buyer, String holdId, List<UUID> pair, String paymentMethod) {
        String body = jsonMapper.writeValueAsString(Map.of(
                "holdId", holdId,
                "tickets",
                        List.of(
                                Map.of("seatId", pair.get(0), "type", "FULL"),
                                Map.of("seatId", pair.get(1), "type", "HALF")),
                "paymentMethod", paymentMethod));
        return post("/orders")
                .with(customer(buyer))
                .contentType(MediaType.APPLICATION_JSON)
                .content(body);
    }

    private RestClient inbox() {
        return RestClient.create("http://" + mailpit.getHost() + ":" + mailpit.getMappedPort(8025));
    }

    private List<String> emailIdsTo(String address) {
        String messages = inbox().get().uri("/api/v1/messages").retrieve().body(String.class);
        return JsonPath.read(messages, "$.messages[?(@.To[0].Address == '" + address + "')].ID");
    }

    private void awaitOrderStatus(UUID buyer, String orderId, String expected) {
        await().atMost(WAIT)
                .untilAsserted(
                        () -> mockMvc.perform(get("/orders/{orderId}", orderId).with(customer(buyer)))
                                .andExpect(jsonPath("$.status").value(expected)));
    }

    private void publishPaymentResult(String orderId, String type, String body) {
        ProducerRecord<String, String> record = new ProducerRecord<>("payment.events", orderId, body);
        record.headers()
                .add("message-id", UUID.randomUUID().toString().getBytes(UTF_8))
                .add("message-type", type.getBytes(UTF_8))
                .add("occurred-at", Instant.now().toString().getBytes(UTF_8));
        kafkaTemplate.send(record).join();
    }

    /** What the outbox relay put on order.events for this order, read from the start of the topic. */
    private ConsumerRecord<String, String> awaitOrderEvent(String orderId, String type) {
        try (Consumer<String, String> consumer =
                consumerFactory.createConsumer("order-events-reader-" + UUID.randomUUID(), "test")) {
            List<TopicPartition> partitions = consumer.partitionsFor("order.events").stream()
                    .map(partition -> new TopicPartition(partition.topic(), partition.partition()))
                    .toList();
            consumer.assign(partitions);
            consumer.seekToBeginning(partitions);
            List<ConsumerRecord<String, String>> seen = new ArrayList<>();
            return await().atMost(WAIT)
                    .until(
                            () -> {
                                consumer.poll(Duration.ofMillis(500)).forEach(seen::add);
                                return seen.stream()
                                        .filter(record -> orderId.equals(record.key())
                                                && type.equals(header(record, "message-type")))
                                        .findFirst()
                                        .orElse(null);
                            },
                            record -> record != null);
        }
    }

    private static String header(ConsumerRecord<String, String> record, String name) {
        Header header = record.headers().lastHeader(name);
        return header == null ? null : new String(header.value(), UTF_8);
    }
}
