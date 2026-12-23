package br.dev.erick.soldout.contract;

import com.networknt.schema.Error;
import com.networknt.schema.InputFormat;
import com.networknt.schema.Schema;
import com.networknt.schema.SchemaRegistry;
import com.networknt.schema.SchemaRegistryConfig;
import com.networknt.schema.SpecificationVersion;
import java.io.IOException;
import java.io.InputStream;
import java.io.UncheckedIOException;
import java.util.List;
import java.util.Locale;
import tools.jackson.databind.DeserializationFeature;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

/**
 * The contract of one message between services (docs/02-design.md §4): a JSON Schema with an example, in the file named
 * after the message-type header. Only tests use it: who sends the message checks the JSON it writes, who reads it reads
 * the example. No service shares a class with another.
 */
public final class MessageContract {

    /**
     * By default a format such as uuid is only a note about the field; here a wrong one breaks the contract. The
     * problems are named in English, whatever the machine's language.
     */
    private static final SchemaRegistry SCHEMAS = SchemaRegistry.withDefaultDialect(
            SpecificationVersion.DRAFT_2020_12,
            registry -> registry.schemaRegistryConfig(SchemaRegistryConfig.builder()
                    .formatAssertionsEnabled(true)
                    .locale(Locale.ENGLISH)
                    .build()));

    /** Keeps an amount as it is written: 396.00, not 396.0. */
    private static final JsonMapper JSON = JsonMapper.builder()
            .enable(DeserializationFeature.USE_BIG_DECIMAL_FOR_FLOATS)
            .build();

    private final JsonNode contract;
    private final Schema schema;

    private MessageContract(JsonNode contract) {
        this.contract = contract;
        this.schema = SCHEMAS.getSchema(contract);
    }

    /** The contract of a message-type, such as OrderPlaced. */
    public static MessageContract of(String messageType) {
        String file = "/contracts/" + messageType + ".schema.json";
        try (InputStream contract = MessageContract.class.getResourceAsStream(file)) {
            if (contract == null) {
                throw new IllegalArgumentException("The message " + messageType + " has no contract: add " + file);
            }
            return new MessageContract(JSON.readTree(contract));
        } catch (IOException unreadable) {
            throw new UncheckedIOException(unreadable);
        }
    }

    /** A message that follows the contract, as it travels. */
    public String example() {
        return contract.at("/examples/0").toString();
    }

    /** The values the contract allows in a field, such as the paymentMethod of OrderPlaced. */
    public List<String> valuesOf(String field) {
        return contract.at("/properties/" + field + "/enum")
                .valueStream()
                .map(JsonNode::asString)
                .toList();
    }

    /** What breaks the contract in this message, one line each; empty when nothing does. */
    public List<String> violations(String message) {
        return schema.validate(message, InputFormat.JSON).stream()
                .map(Error::toString)
                .toList();
    }
}
