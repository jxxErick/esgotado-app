package br.dev.erick.soldout.booking;

import static br.dev.erick.soldout.booking.controller.Logins.customer;
import static java.nio.charset.StandardCharsets.UTF_8;
import static java.util.stream.Collectors.joining;
import static org.assertj.core.api.Assertions.assertThat;
import static org.awaitility.Awaitility.await;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import br.dev.erick.soldout.booking.dto.EventPublishedMessage;
import br.dev.erick.soldout.booking.listener.SeatStatusListener;
import br.dev.erick.soldout.booking.model.EventSeat;
import br.dev.erick.soldout.booking.model.Hold;
import br.dev.erick.soldout.booking.model.HoldStatus;
import br.dev.erick.soldout.booking.model.SeatClaim;
import br.dev.erick.soldout.booking.model.SeatStatus;
import br.dev.erick.soldout.booking.repository.EventSeatRepository;
import br.dev.erick.soldout.booking.repository.HoldRepository;
import br.dev.erick.soldout.booking.service.AdmissionService;
import br.dev.erick.soldout.booking.service.EventSaleService;
import br.dev.erick.soldout.booking.service.HoldExpirationService;
import br.dev.erick.soldout.booking.service.lock.SeatLockStrategy;
import com.jayway.jsonpath.JsonPath;
import java.math.BigDecimal;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.UUID;
import java.util.concurrent.BlockingQueue;
import java.util.concurrent.LinkedBlockingQueue;
import java.util.concurrent.TimeUnit;
import java.util.stream.IntStream;
import java.util.stream.StreamSupport;
import org.apache.kafka.clients.consumer.Consumer;
import org.apache.kafka.clients.consumer.ConsumerRecord;
import org.apache.kafka.clients.consumer.ConsumerRecords;
import org.apache.kafka.clients.producer.ProducerRecord;
import org.apache.kafka.common.TopicPartition;
import org.apache.kafka.common.header.Header;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.http.MediaType;
import org.springframework.kafka.config.KafkaListenerEndpointRegistry;
import org.springframework.kafka.core.ConsumerFactory;
import org.springframework.kafka.core.KafkaTemplate;
import org.springframework.kafka.test.utils.ContainerTestUtils;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.transaction.support.TransactionTemplate;
import tools.jackson.databind.json.JsonMapper;

/** From the catalog's message to the live map, with real Postgres, Kafka and Redis (T2.2–T2.7, RNF03). */
@IntegrationTest
class BookingFlowIntegrationTest {

    private static final Duration WAIT = Duration.ofSeconds(20);

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private KafkaTemplate<String, String> kafkaTemplate;

    @Autowired
    private ConsumerFactory<String, String> consumerFactory;

    @Autowired
    private KafkaListenerEndpointRegistry listeners;

    @Autowired
    private JsonMapper jsonMapper;

    @Autowired
    private EventSaleService eventSales;

    @Autowired
    private EventSeatRepository seats;

    @Autowired
    private HoldRepository holds;

    @Autowired
    private SeatLockStrategy seatLock;

    @Autowired
    private HoldExpirationService holdExpiration;

    @Autowired
    private AdmissionService admission;

    @Autowired
    private TransactionTemplate transactions;

    @LocalServerPort
    private int port;

    private final HttpClient http = HttpClient.newHttpClient();

    @AfterEach
    void closeLiveMaps() {
        http.shutdownNow();
    }

    @Test
    void aPublishedEventGoesOnSaleOnceEvenWhenDeliveredTwice() throws Exception {
        UUID eventId = UUID.randomUUID();
        UUID messageId = UUID.randomUUID();
        String message = eventPublished(eventId, 3, 2);

        publish(eventId, messageId, message);
        publish(eventId, messageId, message);
        // Same key, same partition: once this event is on sale, the two deliveries before it were handled
        UUID nextEvent = UUID.randomUUID();
        publish(eventId, UUID.randomUUID(), eventPublished(nextEvent, 1, 1));
        await().atMost(WAIT).until(() -> seats.countByEventId(nextEvent) > 0);

        assertThat(seats.countByEventId(eventId)).isEqualTo(5);
        mockMvc.perform(get("/events/{eventId}/seats", eventId))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.title").value("Banda X — Turnê 2027"))
                .andExpect(jsonPath("$.sectors[0].name").value("Pista"))
                .andExpect(jsonPath("$.sectors[0].availableSeats").value(3))
                .andExpect(jsonPath("$.sectors[1].name").value("Camarote"))
                .andExpect(jsonPath("$.sectors[1].seats[1].row").value("B"))
                .andExpect(jsonPath("$.sectors[1].seats[1].number").value(2));
    }

    @Test
    void aMessageOutsideTheContractGoesToTheDeadLetters() {
        UUID messageId = UUID.randomUUID();
        publish(UUID.randomUUID(), messageId, "{\"eventId\":");

        try (Consumer<String, String> consumer = consumerFactory.createConsumer("dead-letter-reader", "test")) {
            List<TopicPartition> partitions = consumer.partitionsFor("catalog.events.DLT").stream()
                    .map(partition -> new TopicPartition(partition.topic(), partition.partition()))
                    .toList();
            consumer.assign(partitions);
            consumer.seekToBeginning(partitions);

            ConsumerRecord<String, String> deadLetter = await().atMost(WAIT)
                    .until(() -> withMessageId(consumer.poll(Duration.ofMillis(500)), messageId), Objects::nonNull);

            assertThat(deadLetter.value()).isEqualTo("{\"eventId\":");
        }
    }

    @Test
    void holdingAndReleasingSeatsChangesTheLiveMap() throws Exception {
        UUID eventId = openSale(3, 2);
        List<UUID> pair = seatIdsOf(eventId).subList(0, 2);
        ContainerTestUtils.waitForAssignment(listeners.getListenerContainer(SeatStatusListener.ID), 3);
        BlockingQueue<String> liveMap = openLiveMap(eventId);

        UUID buyer = UUID.randomUUID();
        String key = UUID.randomUUID().toString();
        String created = mockMvc.perform(holdRequest(buyer, key, eventId, pair))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.status").value("ACTIVE"))
                .andExpect(jsonPath("$.total").value(360.0))
                .andReturn()
                .getResponse()
                .getContentAsString();
        String holdId = JsonPath.read(created, "$.holdId");

        assertThat(nextChange(liveMap))
                .contains(pair.get(0).toString(), pair.get(1).toString())
                .contains("\"status\":\"HELD\"");

        // The same request again gives back the same hold
        mockMvc.perform(holdRequest(buyer, key, eventId, pair))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.holdId").value(holdId));
        // Nobody else gets a seat that is held
        mockMvc.perform(holdRequest(UUID.randomUUID(), UUID.randomUUID().toString(), eventId, List.of(pair.get(1))))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.type").value("urn:soldout:problem:seat-unavailable"));
        mockMvc.perform(get("/events/{eventId}/seats", eventId))
                .andExpect(jsonPath("$.sectors[0].availableSeats").value(1))
                .andExpect(jsonPath("$.sectors[0].seats[0].status").value("HELD"));

        mockMvc.perform(delete("/holds/{holdId}", holdId).with(customer(buyer))).andExpect(status().isNoContent());

        assertThat(nextChange(liveMap)).contains("\"status\":\"AVAILABLE\"");
        mockMvc.perform(get("/events/{eventId}/seats", eventId))
                .andExpect(jsonPath("$.sectors[0].availableSeats").value(3));
    }

    @Test
    void theExpirationJobFreesTheSeatsOfOverdueHolds() {
        UUID eventId = openSale(2, 1);
        List<UUID> pair = seatIdsOf(eventId).subList(0, 2);
        Instant now = Instant.now();
        UUID holdId = transactions.execute(status -> {
            Hold hold = holds.save(Hold.start(
                    eventId,
                    UUID.randomUUID(),
                    UUID.randomUUID().toString(),
                    now.minus(Duration.ofMinutes(11)),
                    now.minus(Duration.ofMinutes(1))));
            seatLock.hold(new SeatClaim(eventId, hold.getId(), pair, hold.getExpiresAt()));
            return hold.getId();
        });

        holdExpiration.expireDue();

        assertThat(holds.findById(holdId)).get().extracting(Hold::getStatus).isEqualTo(HoldStatus.EXPIRED);
        assertThat(seats.findByEventIdOrderByPosition(eventId))
                .extracting(EventSeat::getStatus)
                .containsOnly(SeatStatus.AVAILABLE);
    }

    @Test
    void onlyCustomersTheWaitingRoomLetInHoldSeats() throws Exception {
        UUID eventId = openSaleWithWaitingRoom();
        List<UUID> seat = seatIdsOf(eventId).subList(0, 1);
        UUID ana = UUID.randomUUID();
        UUID bia = UUID.randomUUID();

        mockMvc.perform(post("/waiting-room/{eventId}/join", eventId).with(customer(ana)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.state").value("WAITING"))
                .andExpect(jsonPath("$.position").value(1));
        mockMvc.perform(post("/waiting-room/{eventId}/join", eventId).with(customer(bia)))
                .andExpect(jsonPath("$.position").value(2));
        mockMvc.perform(holdRequest(ana, UUID.randomUUID().toString(), eventId, seat))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.type").value("urn:soldout:problem:queue-pass"));

        admission.admitDue();

        String pass = passOf(ana, eventId);
        // One customer per batch: Bia moves up and waits for the next one
        mockMvc.perform(get("/waiting-room/{eventId}", eventId).with(customer(bia)))
                .andExpect(jsonPath("$.state").value("WAITING"))
                .andExpect(jsonPath("$.position").value(1));
        // The pass is Ana's alone
        mockMvc.perform(holdRequest(bia, UUID.randomUUID().toString(), eventId, seat)
                        .header("X-Queue-Pass", pass))
                .andExpect(status().isForbidden());
        mockMvc.perform(holdRequest(ana, UUID.randomUUID().toString(), eventId, seat)
                        .header("X-Queue-Pass", pass))
                .andExpect(status().isCreated());
    }

    @Test
    void aPassFromAnotherEventsLineDoesNotHoldSeatsHere() throws Exception {
        UUID eventId = openSaleWithWaitingRoom();
        UUID otherEvent = openSaleWithWaitingRoom();
        UUID buyer = UUID.randomUUID();
        mockMvc.perform(post("/waiting-room/{eventId}/join", otherEvent).with(customer(buyer)))
                .andExpect(status().isOk());
        admission.admitDue();
        String otherEventsPass = passOf(buyer, otherEvent);

        mockMvc.perform(holdRequest(
                                buyer,
                                UUID.randomUUID().toString(),
                                eventId,
                                seatIdsOf(eventId).subList(0, 1))
                        .header("X-Queue-Pass", otherEventsPass))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.detail")
                        .value("Esse passe da fila não vale aqui. Entre na sala de espera deste evento."));
    }

    private void publish(UUID key, UUID messageId, String body) {
        ProducerRecord<String, String> record = new ProducerRecord<>("catalog.events", key.toString(), body);
        record.headers()
                .add("message-id", messageId.toString().getBytes(UTF_8))
                .add("message-type", "EventPublished".getBytes(UTF_8))
                .add("occurred-at", Instant.now().toString().getBytes(UTF_8));
        kafkaTemplate.send(record).join();
    }

    private String eventPublished(UUID eventId, int pistaSeats, int camaroteSeats) {
        return eventPublished(
                eventId, pistaSeats, camaroteSeats, Map.of("enabled", false, "batchSize", 50, "intervalSeconds", 10));
    }

    /** The catalog's EventPublished, with a field booking does not read (category). */
    private String eventPublished(UUID eventId, int pistaSeats, int camaroteSeats, Map<String, Object> waitingRoom) {
        Map<String, Object> message = new LinkedHashMap<>();
        message.put("eventId", eventId);
        message.put("organizerId", UUID.randomUUID());
        message.put("title", "Banda X — Turnê 2027");
        message.put("category", "SHOW");
        message.put("venueName", "Arena Centro");
        message.put("city", "São Paulo");
        message.put("startsAt", Instant.now().plus(Duration.ofDays(100)).toString());
        message.put("maxSeatsPerOrder", 4);
        message.put("waitingRoom", waitingRoom);
        message.put(
                "sectors",
                List.of(sector("Pista", "180.00", "A", pistaSeats), sector("Camarote", "450.00", "B", camaroteSeats)));
        return jsonMapper.writeValueAsString(message);
    }

    private static Map<String, Object> sector(String name, String price, String row, int seatCount) {
        return Map.of(
                "sectorId",
                UUID.randomUUID(),
                "name",
                name,
                "price",
                new BigDecimal(price),
                "seats",
                IntStream.rangeClosed(1, seatCount)
                        .mapToObj(number -> Map.of("seatId", UUID.randomUUID(), "row", row, "number", number))
                        .toList());
    }

    private UUID openSale(int pistaSeats, int camaroteSeats) {
        UUID eventId = UUID.randomUUID();
        String message = eventPublished(eventId, pistaSeats, camaroteSeats);
        eventSales.openSale(UUID.randomUUID(), jsonMapper.readValue(message, EventPublishedMessage.class));
        return eventId;
    }

    /** A line that lets one customer in per second. */
    private UUID openSaleWithWaitingRoom() {
        UUID eventId = UUID.randomUUID();
        String message = eventPublished(eventId, 2, 1, Map.of("enabled", true, "batchSize", 1, "intervalSeconds", 1));
        eventSales.openSale(UUID.randomUUID(), jsonMapper.readValue(message, EventPublishedMessage.class));
        return eventId;
    }

    private String passOf(UUID buyer, UUID eventId) throws Exception {
        String admitted = mockMvc.perform(
                        get("/waiting-room/{eventId}", eventId).with(customer(buyer)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.state").value("ADMITTED"))
                .andReturn()
                .getResponse()
                .getContentAsString();
        return JsonPath.read(admitted, "$.pass");
    }

    private List<UUID> seatIdsOf(UUID eventId) {
        return seats.findByEventIdOrderByPosition(eventId).stream()
                .map(EventSeat::getSeatId)
                .toList();
    }

    /** Opens the stream like a browser would and collects its lines; the keep-alive comes first. */
    private BlockingQueue<String> openLiveMap(UUID eventId) throws InterruptedException {
        BlockingQueue<String> lines = new LinkedBlockingQueue<>();
        HttpRequest request = HttpRequest.newBuilder(
                        URI.create("http://localhost:%d/events/%s/seats/stream".formatted(port, eventId)))
                .header("Accept", MediaType.TEXT_EVENT_STREAM_VALUE)
                .build();
        http.sendAsync(request, HttpResponse.BodyHandlers.ofLines())
                .thenAccept(response -> response.body().forEach(lines::add));
        assertThat(lines.poll(WAIT.toSeconds(), TimeUnit.SECONDS)).isEqualTo(":keep-alive");
        return lines;
    }

    private static String nextChange(BlockingQueue<String> liveMap) throws InterruptedException {
        long deadline = System.nanoTime() + WAIT.toNanos();
        while (System.nanoTime() < deadline) {
            String line = liveMap.poll(1, TimeUnit.SECONDS);
            if (line != null && line.startsWith("data:")) {
                return line;
            }
        }
        throw new AssertionError("No seat change reached the live map within " + WAIT);
    }

    private static MockHttpServletRequestBuilder holdRequest(
            UUID buyer, String idempotencyKey, UUID eventId, List<UUID> seatIds) {
        String seatList = seatIds.stream().map(seatId -> "\"" + seatId + "\"").collect(joining(","));
        return post("/holds")
                .with(customer(buyer))
                .header("Idempotency-Key", idempotencyKey)
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"eventId\":\"%s\",\"seatIds\":[%s]}".formatted(eventId, seatList));
    }

    private static ConsumerRecord<String, String> withMessageId(
            ConsumerRecords<String, String> records, UUID messageId) {
        return StreamSupport.stream(records.spliterator(), false)
                .filter(record -> {
                    Header header = record.headers().lastHeader("message-id");
                    return header != null && messageId.toString().equals(new String(header.value(), UTF_8));
                })
                .findFirst()
                .orElse(null);
    }
}
