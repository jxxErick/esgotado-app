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
