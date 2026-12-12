package br.dev.erick.soldout.booking.service;

import static java.nio.charset.StandardCharsets.US_ASCII;
import static java.nio.charset.StandardCharsets.UTF_8;

import br.dev.erick.soldout.booking.model.TicketClaims;
import java.security.GeneralSecurityException;
import java.security.KeyPair;
import java.security.Signature;
import java.util.Base64;
import java.util.Optional;
import tools.jackson.core.JacksonException;
import tools.jackson.databind.json.JsonMapper;

/**
 * code = base64url(json claims) + "." + base64url(Ed25519 signature of the first part). Like a JWT without the header:
 * the gate checks it with the public key alone, so a forged or edited QR fails (docs/02-design.md §7.4).
 */
public class Ed25519TicketCodec implements TicketSigner, TicketVerifier {

    private static final String ALGORITHM = "Ed25519";
    private static final Base64.Encoder ENCODER = Base64.getUrlEncoder().withoutPadding();
    private static final Base64.Decoder DECODER = Base64.getUrlDecoder();

    private final KeyPair keyPair;
    private final JsonMapper jsonMapper;

    public Ed25519TicketCodec(KeyPair keyPair, JsonMapper jsonMapper) {
        this.keyPair = keyPair;
        this.jsonMapper = jsonMapper;
    }

    @Override
    public String sign(TicketClaims claims) {
        String payload =
                ENCODER.encodeToString(jsonMapper.writeValueAsString(claims).getBytes(UTF_8));
        try {
            Signature signer = Signature.getInstance(ALGORITHM);
            signer.initSign(keyPair.getPrivate());
            signer.update(payload.getBytes(US_ASCII));
            return payload + "." + ENCODER.encodeToString(signer.sign());
        } catch (GeneralSecurityException unavailable) {
            throw new IllegalStateException("Could not sign the ticket with Ed25519", unavailable);
        }
    }

    @Override
    public Optional<TicketClaims> verify(String code) {
        int dot = code.indexOf('.');
        if (dot <= 0 || dot != code.lastIndexOf('.')) {
            return Optional.empty();
        }
        String payload = code.substring(0, dot);
        try {
            Signature verifier = Signature.getInstance(ALGORITHM);
            verifier.initVerify(keyPair.getPublic());
            verifier.update(payload.getBytes(US_ASCII));
            if (!verifier.verify(DECODER.decode(code.substring(dot + 1)))) {
                return Optional.empty();
            }
            return Optional.of(jsonMapper.readValue(DECODER.decode(payload), TicketClaims.class));
        } catch (GeneralSecurityException | IllegalArgumentException | JacksonException unreadable) {
            return Optional.empty();
        }
    }
}
