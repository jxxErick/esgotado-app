package br.dev.erick.soldout.catalog.controller;

import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;

import java.util.UUID;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.test.web.servlet.request.RequestPostProcessor;

/** Logged-in users for MockMvc, with the realm roles Keycloak would put in their tokens. */
public final class Logins {

    public static final UUID ORGANIZER = UUID.fromString("6b1f3c2a-0000-4000-8000-000000000001");

    private Logins() {}

    public static RequestPostProcessor organizer() {
        return organizer(ORGANIZER);
    }

    public static RequestPostProcessor organizer(UUID userId) {
        return user(userId, "organizer");
    }

    public static RequestPostProcessor customer() {
        return user(UUID.randomUUID(), "customer");
    }

    private static RequestPostProcessor user(UUID userId, String role) {
        return jwt().jwt(token -> token.subject(userId.toString()))
                .authorities(new SimpleGrantedAuthority("ROLE_" + role));
    }
}
