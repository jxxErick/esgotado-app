package br.dev.erick.soldout.catalog.config;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.Test;
import org.springframework.security.core.GrantedAuthority;
import org.springframework.security.oauth2.jwt.Jwt;

class SecurityConfigTest {

    @Test
    void turnsKeycloakRealmRolesIntoSpringRoles() {
        Jwt jwt = token(Map.of("realm_access", Map.of("roles", List.of("customer", "organizer"))));

        assertThat(SecurityConfig.realmRoles(jwt))
                .extracting(GrantedAuthority::getAuthority)
                .containsExactly("ROLE_customer", "ROLE_organizer");
    }

    @Test
    void givesNoRoleWhenTheTokenHasNoRealmAccess() {
        Jwt jwt = token(Map.of("scope", "openid"));

        assertThat(SecurityConfig.realmRoles(jwt)).isEmpty();
    }

    private static Jwt token(Map<String, Object> claims) {
        return Jwt.withTokenValue("token")
                .header("alg", "RS256")
                .subject("3f1c2b9e-0000-4000-8000-000000000001")
                .claims(all -> all.putAll(claims))
                .build();
    }
}
