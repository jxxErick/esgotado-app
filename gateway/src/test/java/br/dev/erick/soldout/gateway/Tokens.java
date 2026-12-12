package br.dev.erick.soldout.gateway;

import com.nimbusds.jose.JOSEException;
import com.nimbusds.jose.JWSAlgorithm;
import com.nimbusds.jose.JWSHeader;
import com.nimbusds.jose.crypto.RSASSASigner;
import com.nimbusds.jwt.JWTClaimsSet;
import com.nimbusds.jwt.SignedJWT;
import java.security.KeyPair;
import java.security.KeyPairGenerator;
import java.security.NoSuchAlgorithmException;
import java.security.interfaces.RSAPublicKey;
import java.time.Duration;
import java.time.Instant;
import java.util.Date;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/** Tokens signed the way Keycloak signs them, with a key pair made for the tests. */
final class Tokens {

    static final String ISSUER = "http://localhost:8040/auth/realms/soldout";

    private static final KeyPair KEYS = rsaKeyPair();
    private static final KeyPair SOMEONE_ELSES_KEYS = rsaKeyPair();

    private Tokens() {}

    static RSAPublicKey publicKey() {
        return (RSAPublicKey) KEYS.getPublic();
    }

    /** A customer of their own, so each test starts with untouched rate limit buckets. */
    static String customer() {
        return of(UUID.randomUUID().toString(), "customer");
    }

    static String admin() {
        return of(UUID.randomUUID().toString(), "admin");
    }

    static String of(String subject, String... roles) {
        Instant now = Instant.now();
        return sign(KEYS, ISSUER, subject, now, now.plus(Duration.ofMinutes(5)), roles);
    }

    static String expired() {
        Instant now = Instant.now();
        return sign(KEYS, ISSUER, "late", now.minus(Duration.ofMinutes(20)), now.minus(Duration.ofMinutes(10)));
    }

    static String fromAnotherIssuer() {
        Instant now = Instant.now();
        return sign(KEYS, "http://evil.example/realms/soldout", "stranger", now, now.plus(Duration.ofMinutes(5)));
    }

    static String signedWithAnotherKey() {
        Instant now = Instant.now();
        return sign(SOMEONE_ELSES_KEYS, ISSUER, "forger", now, now.plus(Duration.ofMinutes(5)), "admin");
    }

    private static String sign(
            KeyPair keys, String issuer, String subject, Instant issuedAt, Instant expiresAt, String... roles) {
        JWTClaimsSet claims = new JWTClaimsSet.Builder()
                .issuer(issuer)
                .subject(subject)
                .issueTime(Date.from(issuedAt))
                .expirationTime(Date.from(expiresAt))
                .claim("realm_access", Map.of("roles", List.of(roles)))
                .build();
        SignedJWT token = new SignedJWT(
                new JWSHeader.Builder(JWSAlgorithm.RS256).keyID("test").build(), claims);
        try {
            token.sign(new RSASSASigner(keys.getPrivate()));
        } catch (JOSEException exception) {
            throw new IllegalStateException("Could not sign the test token", exception);
        }
        return token.serialize();
    }

    private static KeyPair rsaKeyPair() {
        try {
            KeyPairGenerator generator = KeyPairGenerator.getInstance("RSA");
            generator.initialize(2048);
            return generator.generateKeyPair();
        } catch (NoSuchAlgorithmException exception) {
            throw new IllegalStateException(exception);
        }
    }
}
