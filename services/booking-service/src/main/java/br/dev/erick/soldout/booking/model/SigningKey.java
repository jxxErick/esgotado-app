package br.dev.erick.soldout.booking.model;

import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import java.time.Instant;

/** A key pair kept in the database, both halves base64 (X.509 public, PKCS#8 private) (docs/02-design.md §9). */
@Entity
public class SigningKey {

    @Id
    private String id;

    private String algorithm;
    private String publicKey;
    private String privateKey;
    private Instant createdAt;

    protected SigningKey() {}

    public String getId() {
        return id;
    }

    public String getAlgorithm() {
        return algorithm;
    }

    public String getPublicKey() {
        return publicKey;
    }

    public String getPrivateKey() {
        return privateKey;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }
}
