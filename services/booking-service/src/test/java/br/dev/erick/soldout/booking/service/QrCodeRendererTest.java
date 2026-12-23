package br.dev.erick.soldout.booking.service;

import static org.assertj.core.api.Assertions.assertThat;

import br.dev.erick.soldout.booking.model.TicketClaims;
import java.security.KeyPairGenerator;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.json.JsonMapper;

class QrCodeRendererTest {

    private final QrCodeRenderer renderer = new QrCodeRenderer();

    @Test
    void theGateReadsTheSignedCodeBack() throws Exception {
        Ed25519TicketCodec codec = new Ed25519TicketCodec(
                KeyPairGenerator.getInstance("Ed25519").generateKeyPair(),
                JsonMapper.builder().build());
        TicketClaims claims = new TicketClaims(UUID.randomUUID(), UUID.randomUUID());

        byte[] png = renderer.png(codec.sign(claims));

        assertThat(codec.verify(QrImages.read(png))).contains(claims);
        assertThat(png).as("light enough for an e-mail").hasSizeLessThan(5_000);
    }
}
