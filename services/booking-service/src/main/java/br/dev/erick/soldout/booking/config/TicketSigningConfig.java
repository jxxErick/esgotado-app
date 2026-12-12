package br.dev.erick.soldout.booking.config;

import br.dev.erick.soldout.booking.service.Ed25519TicketCodec;
import br.dev.erick.soldout.booking.service.SigningKeyService;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import tools.jackson.databind.json.JsonMapper;

/** The ticket signer and verifier, with the key pair every booking instance shares (docs/02-design.md §7.4). */
@Configuration
public class TicketSigningConfig {

    @Bean
    Ed25519TicketCodec ticketCodec(SigningKeyService signingKeys, JsonMapper jsonMapper) {
        return new Ed25519TicketCodec(signingKeys.ticketKeyPair(), jsonMapper);
    }
}
