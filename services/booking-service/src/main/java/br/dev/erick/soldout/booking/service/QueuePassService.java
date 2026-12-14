package br.dev.erick.soldout.booking.service;

import br.dev.erick.soldout.booking.config.WaitingRoomProperties;
import br.dev.erick.soldout.booking.exception.QueuePassException;
import java.nio.charset.StandardCharsets;
import java.security.GeneralSecurityException;
import java.security.MessageDigest;
import java.time.Instant;
import java.util.Base64;
import java.util.Optional;
import java.util.UUID;
import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import org.springframework.stereotype.Service;

/**
 * The queue pass (RF25, RF26): which customer got through which event's line, and until when, signed with
 * HMAC-SHA256. Any booking instance checks it with the shared key, without asking Redis. The token is
 * base64url(eventId:customerId:expiresAt) "." base64url(signature), with expiresAt in epoch milliseconds.
 */
@Service
public class QueuePassService {

    private static final String ALGORITHM = "HmacSHA256";
    private static final Base64.Encoder ENCODER = Base64.getUrlEncoder().withoutPadding();
    private static final Base64.Decoder DECODER = Base64.getUrlDecoder();

    private final SecretKeySpec key;

    public QueuePassService(WaitingRoomProperties properties) {
        this.key = new SecretKeySpec(properties.passSecret().getBytes(StandardCharsets.UTF_8), ALGORITHM);
    }

    public String issue(UUID eventId, UUID customerId, Instant expiresAt) {
        byte[] claims = (eventId + ":" + customerId + ":" + expiresAt.toEpochMilli()).getBytes(StandardCharsets.UTF_8);
        return ENCODER.encodeToString(claims) + "." + ENCODER.encodeToString(sign(claims));
    }

    /** Lets a hold through only with this customer's pass for this event, before it runs out (RF26). */
    public void check(String pass, UUID eventId, UUID customerId, Instant now) {
        if (pass == null || pass.isBlank()) {
            throw QueuePassException.missing();
        }
        Claims claims = read(pass).orElseThrow(QueuePassException::invalid);
        if (!claims.eventId().equals(eventId) || !claims.customerId().equals(customerId)) {
            throw QueuePassException.invalid();
        }
        if (!now.isBefore(claims.expiresAt())) {
            throw QueuePassException.expired();
        }
    }

    /** Empty for anything this service did not sign, or signed and then changed. */
    private Optional<Claims> read(String pass) {
        int dot = pass.indexOf('.');
        if (dot < 0) {
            return Optional.empty();
        }
        try {
            byte[] claims = DECODER.decode(pass.substring(0, dot));
            byte[] signature = DECODER.decode(pass.substring(dot + 1));
            if (!MessageDigest.isEqual(sign(claims), signature)) {
                return Optional.empty();
            }
            String[] parts = new String(claims, StandardCharsets.UTF_8).split(":");
            if (parts.length != 3) {
                return Optional.empty();
            }
            return Optional.of(new Claims(
                    UUID.fromString(parts[0]),
                    UUID.fromString(parts[1]),
                    Instant.ofEpochMilli(Long.parseLong(parts[2]))));
        } catch (IllegalArgumentException malformed) {
            // Bad base64, UUID or number
            return Optional.empty();
        }
    }

    private byte[] sign(byte[] claims) {
        try {
            Mac mac = Mac.getInstance(ALGORITHM);
            mac.init(key);
            return mac.doFinal(claims);
        } catch (GeneralSecurityException exception) {
            throw new IllegalStateException("Every JDK has HmacSHA256", exception);
        }
    }

    private record Claims(UUID eventId, UUID customerId, Instant expiresAt) {}
}
