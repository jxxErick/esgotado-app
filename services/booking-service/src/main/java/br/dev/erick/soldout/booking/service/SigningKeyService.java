package br.dev.erick.soldout.booking.service;

import br.dev.erick.soldout.booking.model.SigningKey;
import br.dev.erick.soldout.booking.repository.SigningKeyRepository;
import java.security.GeneralSecurityException;
import java.security.KeyFactory;
import java.security.KeyPair;
import java.security.KeyPairGenerator;
import java.security.spec.PKCS8EncodedKeySpec;
import java.security.spec.X509EncodedKeySpec;
import java.time.Clock;
import java.util.Base64;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The ticket key pair: created on the first start and the same for every instance afterwards (docs/02-design.md §9). */
@Service
public class SigningKeyService {

    static final String TICKET_KEY = "tickets";
    private static final String ALGORITHM = "Ed25519";
    private static final Logger log = LoggerFactory.getLogger(SigningKeyService.class);

    private final SigningKeyRepository keys;
    private final Clock clock;

    public SigningKeyService(SigningKeyRepository keys, Clock clock) {
        this.keys = keys;
        this.clock = clock;
    }

    @Transactional
    public KeyPair ticketKeyPair() {
        SigningKey stored = keys.findById(TICKET_KEY).orElseGet(this::createTicketKey);
        try {
            KeyFactory factory = KeyFactory.getInstance(stored.getAlgorithm());
            return new KeyPair(
                    factory.generatePublic(new X509EncodedKeySpec(decode(stored.getPublicKey()))),
                    factory.generatePrivate(new PKCS8EncodedKeySpec(decode(stored.getPrivateKey()))));
        } catch (GeneralSecurityException unreadable) {
            throw new IllegalStateException("The stored ticket key cannot be read", unreadable);
        }
    }

    /** Another instance may create it at the same moment: whichever insert lands first is the key for everyone. */
    private SigningKey createTicketKey() {
        try {
            KeyPair fresh = KeyPairGenerator.getInstance(ALGORITHM).generateKeyPair();
            if (keys.insertIfAbsent(
                            TICKET_KEY,
                            ALGORITHM,
                            encode(fresh.getPublic().getEncoded()),
                            encode(fresh.getPrivate().getEncoded()),
                            clock.instant())
                    == 1) {
                log.info("Created the {} key that signs the tickets", ALGORITHM);
            }
        } catch (GeneralSecurityException unavailable) {
            throw new IllegalStateException(ALGORITHM + " is not available in this JVM", unavailable);
        }
        return keys.findById(TICKET_KEY).orElseThrow();
    }

    private static String encode(byte[] key) {
        return Base64.getEncoder().encodeToString(key);
    }

    private static byte[] decode(String key) {
        return Base64.getDecoder().decode(key);
    }
}
