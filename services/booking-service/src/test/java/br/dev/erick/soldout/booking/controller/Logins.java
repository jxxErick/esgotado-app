package br.dev.erick.soldout.booking.controller;

import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;

import java.util.UUID;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.test.web.servlet.request.RequestPostProcessor;

/** Logged-in users for MockMvc, with the realm roles Keycloak would put in their tokens. */
public final class Logins {

    private Logins() {}

    public static RequestPostProcessor customer(UUID userId) {
        return user(userId, "customer");
    }

    /** A customer whose token carries an address, which Keycloak says the customer has confirmed or not. */
    public static RequestPostProcessor customer(UUID userId, String email, boolean confirmed) {
        return jwt().jwt(token ->
                        token.subject(userId.toString()).claim("email", email).claim("email_verified", confirmed))
                .authorities(new SimpleGrantedAuthority("ROLE_customer"));
    }

    public static RequestPostProcessor organizer() {
        return organizer(UUID.randomUUID());
    }

    public static RequestPostProcessor organizer(UUID userId) {
        return user(userId, "organizer");
    }

    public static RequestPostProcessor gate() {
        return user(UUID.randomUUID(), "gate");
    }

    private static RequestPostProcessor user(UUID userId, String role) {
        return jwt().jwt(token -> token.subject(userId.toString()))
                .authorities(new SimpleGrantedAuthority("ROLE_" + role));
    }
}
