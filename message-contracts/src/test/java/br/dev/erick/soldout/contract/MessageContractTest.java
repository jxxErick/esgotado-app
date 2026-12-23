package br.dev.erick.soldout.contract;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.networknt.schema.InputFormat;
import com.networknt.schema.Schema;
import com.networknt.schema.SchemaLocation;
import com.networknt.schema.SchemaRegistry;
import com.networknt.schema.SpecificationVersion;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.function.Consumer;
import java.util.stream.Stream;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.Arguments;
import org.junit.jupiter.params.provider.MethodSource;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;
import tools.jackson.databind.node.ObjectNode;

class MessageContractTest {

    private static final Path CONTRACTS = Path.of("src/main/resources/contracts");
    private static final String SUFFIX = ".schema.json";
    private static final JsonMapper JSON = JsonMapper.builder().build();

    static List<String> everyMessage() throws IOException {
        try (Stream<Path> files = Files.list(CONTRACTS)) {
            return files.map(file -> file.getFileName().toString().replace(SUFFIX, ""))
                    .sorted()
                    .toList();
        }
    }

    @ParameterizedTest
    @MethodSource("everyMessage")
    void theExampleFollowsTheContract(String messageType) {
        MessageContract contract = MessageContract.of(messageType);

        assertThat(contract.violations(contract.example())).isEmpty();
    }

    @ParameterizedTest
    @MethodSource("everyMessage")
    void theContractIsAValidSchemaNamedAfterTheMessage(String messageType) throws IOException {
        Schema schemaOfSchemas = SchemaRegistry.withDefaultDialect(SpecificationVersion.DRAFT_2020_12)
                .getSchema(SchemaLocation.of(SpecificationVersion.DRAFT_2020_12.getDialectId()));
        String contract = Files.readString(CONTRACTS.resolve(messageType + SUFFIX));

        assertThat(schemaOfSchemas.validate(contract, InputFormat.JSON)).isEmpty();
        assertThat(JSON.readTree(contract).get("title").asString()).isEqualTo(messageType);
    }

    /** Who reads never has to guess: every field always travels, and none travels outside the contract. */
    @ParameterizedTest
    @MethodSource("everyMessage")
    void noFieldIsOptionalOrLeftOut(String messageType) throws IOException {
        JsonNode contract = JSON.readTree(Files.readString(CONTRACTS.resolve(messageType + SUFFIX)));

        assertThat(objectsIn(contract)).isNotEmpty().allSatisfy(object -> {
            assertThat(object.get("required").valueStream().map(JsonNode::asString))
                    .containsExactlyInAnyOrderElementsOf(
                            object.get("properties").propertyNames());
            assertThat(object.get("additionalProperties").asBoolean(true)).isFalse();
        });
    }

    /** The message and every object inside it, such as the seats of a sector. */
    private static Stream<JsonNode> objectsIn(JsonNode schema) {
        Stream<JsonNode> nested = schema.valueStream().flatMap(MessageContractTest::objectsIn);
        return schema.has("properties") ? Stream.concat(Stream.of(schema), nested) : nested;
    }

    static Stream<Arguments> brokenOrders() {
        return Stream.of(
                broken("a missing field", order -> order.remove("amount"), "amount"),
                broken("a field nobody agreed on", order -> order.put("couponCode", "NATAL25"), "couponCode"),
                broken("money as text", order -> order.put("amount", "396.00"), "/amount"),
                broken("a fraction of a cent", order -> order.put("amount", 396.005), "/amount"),
                broken("nothing to pay", order -> order.put("amount", 0), "/amount"),
                broken("an id that is not a UUID", order -> order.put("orderId", "42"), "/orderId"),
                broken("a date in another format", order -> order.put("expiresAt", "22/12/2026"), "/expiresAt"),
                broken("an unknown payment method", order -> order.put("paymentMethod", "BARTER"), "/paymentMethod"));
    }

    private static Arguments broken(String problem, Consumer<ObjectNode> change, String field) {
        return Arguments.of(problem, change, field);
    }

    @ParameterizedTest(name = "{0}")
    @MethodSource("brokenOrders")
    void saysWhichFieldBreaksTheContract(String problem, Consumer<ObjectNode> change, String field) {
        MessageContract contract = MessageContract.of("OrderPlaced");
        ObjectNode order = (ObjectNode) JSON.readTree(contract.example());
        change.accept(order);

        assertThat(contract.violations(order.toString()))
                .singleElement()
                .asString()
                .contains(field);
    }

    @Test
    void namesTheProblemInEnglishOnEveryMachine() {
        assertThat(MessageContract.of("OrderExpired").violations("{}"))
                .containsExactly(": required property 'orderId' not found");
    }

    @Test
    void theExampleKeepsTheCentsAsWritten() {
        assertThat(MessageContract.of("OrderPlaced").example()).contains("\"amount\":396.00,");
    }

    @Test
    void listsTheValuesAFieldMayHave() {
        assertThat(MessageContract.of("OrderPlaced").valuesOf("paymentMethod")).contains("PIX", "CARD");
        assertThat(MessageContract.of("OrderPlaced").valuesOf("amount")).isEmpty();
    }

    @Test
    void aMessageWithoutAContractSaysWhereToWriteIt() {
        assertThatThrownBy(() -> MessageContract.of("OrderForgotten"))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessageContaining("/contracts/OrderForgotten.schema.json");
    }
}
