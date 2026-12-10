package br.dev.erick.soldout.catalog;

import static br.dev.erick.soldout.catalog.controller.Logins.organizer;
import static java.nio.charset.StandardCharsets.UTF_8;
import static java.time.temporal.ChronoUnit.DAYS;
import static java.time.temporal.ChronoUnit.SECONDS;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.apache.kafka.clients.consumer.ConsumerConfig;
import org.apache.kafka.clients.consumer.ConsumerRecord;
import org.apache.kafka.clients.consumer.KafkaConsumer;
import org.apache.kafka.common.TopicPartition;
import org.apache.kafka.common.serialization.StringDeserializer;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.testcontainers.kafka.KafkaContainer;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

/** The whole catalog against real Postgres and Kafka: from the organizer's first venue to EventPublished on the topic. */
@SpringBootTest
@AutoConfigureMockMvc
@Import(TestcontainersConfiguration.class)
class CatalogFlowIntegrationTest {

    private static final String TOPIC = "catalog.events";

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private JsonMapper jsonMapper;

    @Autowired
    private KafkaContainer kafka;

    @Autowired
    private Clock clock;

    @Test
    void publishedEventReachesTheShowcaseAndKafka() throws Exception {
        UUID owner = UUID.randomUUID();
        String tag = uniqueWord();
        Instant startsAt = clock.instant().plus(30, DAYS).truncatedTo(SECONDS);
        JsonNode venue = createVenue(owner, "Arena Centro", "Pista", 2, 5, "Camarote", 1, 4);
        String eventId = createDraft(owner, venue, "Noite do Rock " + tag, startsAt);

        // RF03: without every price, sales stay closed
        perform(post("/events/{eventId}/publish", eventId).with(organizer(owner)), null)
                .andExpect(status().is(422));

        setPrices(owner, eventId, venue, "150.00", "400.00");
        perform(post("/events/{eventId}/publish", eventId).with(organizer(owner)), null)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("PUBLISHED"));

        // RF05: anyone finds it, typing the city without accents
        perform(get("/events").param("city", "sao paulo").param("q", tag), null)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.totalEvents").value(1))
                .andExpect(jsonPath("$.events[0].id").value(eventId))
                .andExpect(jsonPath("$.events[0].city").value("São Paulo"))
                .andExpect(jsonPath("$.events[0].priceFrom").value(150.0));
        perform(get("/events").param("q", tag).param("category", "THEATER"), null)
                .andExpect(jsonPath("$.totalEvents").value(0));
        perform(get("/events/{eventId}", eventId), null)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.sectors[1].price").value(400.0));

        // RF04: the seat map with its prices reaches the booking service through Kafka
        ConsumerRecord<String, String> record = awaitMessage(eventId);
        assertThat(header(record, "message-type")).isEqualTo("EventPublished");
        assertThat(UUID.fromString(header(record, "message-id"))).isNotNull();
        assertThat(Instant.parse(header(record, "occurred-at"))).isBeforeOrEqualTo(clock.instant());
        JsonNode message = jsonMapper.readTree(record.value());
        assertThat(message.get("eventId").asString()).isEqualTo(eventId);
        assertThat(message.get("organizerId").asString()).isEqualTo(owner.toString());
        assertThat(message.get("startsAt").asString()).isEqualTo(startsAt.toString());
        assertThat(message.at("/waitingRoom/enabled").asBoolean()).isFalse();
        assertThat(message.at("/sectors/0/name").asString()).isEqualTo("Pista");
        assertThat(message.at("/sectors/0/price").asDouble()).isEqualTo(150.0);
        assertThat(message.at("/sectors/0/seats").size()).isEqualTo(10);
        assertThat(message.at("/sectors/0/seats/0/row").asString()).isEqualTo("A");
        assertThat(message.at("/sectors/0/seats/9/row").asString()).isEqualTo("B");
        assertThat(message.at("/sectors/0/seats/9/number").asInt()).isEqualTo(5);
        assertThat(message.at("/sectors/1/seats").size()).isEqualTo(4);
    }

    @Test
    void theBiggestVenueStillFitsInOneMessage() throws Exception {
        UUID owner = UUID.randomUUID();
        JsonNode venue = createVenue(owner, "Estádio", "Arquibancada", 49, 100, "Cadeira", 1, 100);
        assertThat(venue.get("seatCount").asInt()).isEqualTo(5000);
        String eventId = createDraft(
                owner, venue, "Final " + uniqueWord(), clock.instant().plus(60, DAYS));
        setPrices(owner, eventId, venue, "90.00", "250.00");

        perform(post("/events/{eventId}/publish", eventId).with(organizer(owner)), null)
                .andExpect(status().isOk());

        JsonNode message = jsonMapper.readTree(awaitMessage(eventId).value());
        assertThat(message.at("/sectors/0/seats").size()).isEqualTo(4900);
        assertThat(message.at("/sectors/0/seats/4899/row").asString()).isEqualTo("AW");
        assertThat(message.at("/sectors/1/seats").size()).isEqualTo(100);
    }

    @Test
    void draftsStayOutOfTheShowcase() throws Exception {
        UUID owner = UUID.randomUUID();
        String tag = uniqueWord();
        JsonNode venue = createVenue(owner, "Teatro", "Plateia", 1, 10, "Balcão", 1, 10);
        String eventId = createDraft(
                owner, venue, "Ensaio aberto " + tag, clock.instant().plus(10, DAYS));

        perform(get("/events").param("q", tag), null)
                .andExpect(jsonPath("$.totalEvents").value(0));
        perform(get("/events/{eventId}", eventId), null).andExpect(status().isNotFound());
        perform(get("/events/mine").with(organizer(owner)), null)
                .andExpect(jsonPath("$[0].id").value(eventId))
                .andExpect(jsonPath("$[0].status").value("DRAFT"));
    }

    @Test
    void organizersOnlySeeTheirOwnVenues() throws Exception {
        UUID owner = UUID.randomUUID();
        String venueId = createVenue(owner, "Casa de Shows", "Pista", 1, 10, "Mezanino", 1, 10)
                .get("id")
                .asString();

        perform(get("/venues").with(organizer(owner)), null)
                .andExpect(jsonPath("$.length()").value(1))
                .andExpect(jsonPath("$[0].id").value(venueId));
        perform(get("/venues").with(organizer(UUID.randomUUID())), null)
                .andExpect(jsonPath("$.length()").value(0));
        perform(get("/venues/{venueId}", venueId).with(organizer(UUID.randomUUID())), null)
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.detail").value("Esse local é de outro organizador."));
    }

    private JsonNode createVenue(
            UUID owner,
            String name,
            String first,
            int firstRows,
            int firstSeats,
            String second,
            int secondRows,
            int secondSeats)
            throws Exception {
        String request = """
                {"name": "%s", "city": "São Paulo", "address": "Av. Paulista, 1000",
                 "sectors": [{"name": "%s", "rowCount": %d, "seatsPerRow": %d},
                             {"name": "%s", "rowCount": %d, "seatsPerRow": %d}]}
                """.formatted(name, first, firstRows, firstSeats, second, secondRows, secondSeats);
        return bodyOf(perform(post("/venues").with(organizer(owner)), request).andExpect(status().isCreated()));
    }

    private String createDraft(UUID owner, JsonNode venue, String title, Instant startsAt) throws Exception {
        String request = """
                {"venueId": "%s", "title": "%s", "category": "SHOW", "startsAt": "%s", "maxSeatsPerOrder": 4}
                """.formatted(venue.get("id").asString(), title, startsAt);
        return bodyOf(perform(post("/events").with(organizer(owner)), request).andExpect(status().isCreated()))
                .get("id")
                .asString();
    }

    private void setPrices(UUID owner, String eventId, JsonNode venue, String firstPrice, String secondPrice)
            throws Exception {
        String request = """
                {"prices": [{"sectorId": "%s", "price": %s}, {"sectorId": "%s", "price": %s}]}
                """.formatted(
                        venue.at("/sectors/0/id").asString(), firstPrice,
                        venue.at("/sectors/1/id").asString(), secondPrice);
        perform(put("/events/{eventId}/prices", eventId).with(organizer(owner)), request)
                .andExpect(status().isOk());
    }

    private ResultActions perform(MockHttpServletRequestBuilder request, String body) throws Exception {
        if (body != null) {
            request.contentType(MediaType.APPLICATION_JSON).content(body);
        }
        return mockMvc.perform(request);
    }

    private JsonNode bodyOf(ResultActions result) throws Exception {
        return jsonMapper.readTree(result.andReturn().getResponse().getContentAsString(UTF_8));
    }

    /** Reads the topic from the start, as a new consumer would, until the event's message shows up. */
    private ConsumerRecord<String, String> awaitMessage(String eventId) {
        Map<String, Object> config = Map.of(
                ConsumerConfig.BOOTSTRAP_SERVERS_CONFIG,
                kafka.getBootstrapServers(),
                ConsumerConfig.ENABLE_AUTO_COMMIT_CONFIG,
                false,
                ConsumerConfig.KEY_DESERIALIZER_CLASS_CONFIG,
                StringDeserializer.class,
                ConsumerConfig.VALUE_DESERIALIZER_CLASS_CONFIG,
                StringDeserializer.class);
        try (KafkaConsumer<String, String> consumer = new KafkaConsumer<>(config)) {
            List<TopicPartition> partitions = consumer.partitionsFor(TOPIC).stream()
                    .map(partition -> new TopicPartition(TOPIC, partition.partition()))
                    .toList();
            consumer.assign(partitions);
            consumer.seekToBeginning(partitions);
            for (int round = 0; round < 40; round++) {
                for (ConsumerRecord<String, String> record : consumer.poll(Duration.ofMillis(500))) {
                    if (eventId.equals(record.key())) {
                        return record;
                    }
                }
            }
        }
        throw new AssertionError("No message for event " + eventId + " reached " + TOPIC);
    }

    private static String header(ConsumerRecord<String, String> record, String name) {
        return new String(record.headers().lastHeader(name).value(), UTF_8);
    }

    /** A word no other test uses, so searches only find what this test created. */
    private static String uniqueWord() {
        return "tag" + UUID.randomUUID().toString().substring(0, 8);
    }
}
