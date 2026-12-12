package br.dev.erick.soldout.booking.service;

import static org.assertj.core.api.Assertions.assertThat;

import br.dev.erick.soldout.booking.model.TicketClaims;
import java.security.KeyPair;
import java.security.KeyPairGenerator;
import java.util.Base64;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.json.JsonMapper;

class Ed25519TicketCodecTest {

    private static final JsonMapper JSON = JsonMapper.builder().build();
    private static final TicketClaims CLAIMS = new TicketClaims(UUID.randomUUID(), UUID.randomUUID());

    private final Ed25519TicketCodec codec = new Ed25519TicketCodec(newKeyPair(), JSON);

    @Test
    void readsBackTheClaimsItSigned() {
        String code = codec.sign(CLAIMS);

        assertThat(code).matches("[A-Za-z0-9_-]+\\.[A-Za-z0-9_-]+");
        assertThat(codec.verify(code)).contains(CLAIMS);
    }

    @Test
    void refusesACodeWhoseClaimsWereEdited() {
        String code = codec.sign(CLAIMS);
        String otherClaims = Base64.getUrlEncoder()
                .withoutPadding()
                .encodeToString(JSON.writeValueAsBytes(new TicketClaims(UUID.randomUUID(), CLAIMS.eventId())));

        assertThat(codec.verify(otherClaims + code.substring(code.indexOf('.'))))
                .isEmpty();
    }

    @Test
    void refusesACodeSignedWithAnotherKey() {
        String forged = new Ed25519TicketCodec(newKeyPair(), JSON).sign(CLAIMS);

        assertThat(codec.verify(forged)).isEmpty();
    }

    @Test
    void refusesWhatIsNotACode() {
        assertThat(codec.verify("")).isEmpty();
        assertThat(codec.verify("no-dot-at-all")).isEmpty();
        assertThat(codec.verify("a.b.c")).isEmpty();
        assertThat(codec.verify("!!!.???")).isEmpty();
    }

    private static KeyPair newKeyPair() {
        try {
            return KeyPairGenerator.getInstance("Ed25519").generateKeyPair();
        } catch (java.security.NoSuchAlgorithmException unavailable) {
            throw new IllegalStateException(unavailable);
        }
    }
}
