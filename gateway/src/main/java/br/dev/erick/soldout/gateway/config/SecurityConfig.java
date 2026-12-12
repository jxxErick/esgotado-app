package br.dev.erick.soldout.gateway.config;

import br.dev.erick.soldout.gateway.exception.ApiExceptionHandler;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.security.config.annotation.web.reactive.EnableWebFluxSecurity;
import org.springframework.security.config.web.server.ServerHttpSecurity;
import org.springframework.security.core.AuthenticationException;
import org.springframework.security.core.GrantedAuthority;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.oauth2.core.OAuth2AuthenticationException;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.server.resource.authentication.ReactiveJwtAuthenticationConverter;
import org.springframework.security.web.server.SecurityWebFilterChain;
import org.springframework.security.web.server.ServerAuthenticationEntryPoint;
import org.springframework.security.web.server.authorization.ServerAccessDeniedHandler;
import org.springframework.security.web.server.context.NoOpServerSecurityContextRepository;
import org.springframework.security.web.server.savedrequest.NoOpServerRequestCache;
import reactor.core.publisher.Flux;

/**
 * The first check of every token (docs/02-design.md §9): a private route never sees a request without a valid Keycloak
 * token, and each service checks the token again with its own roles. Public reads stay open, the chaos switch is admin
 * only (the bank simulator has no login of its own) and whatever the gateway does not route is denied.
 */
@Configuration
@EnableWebFluxSecurity
public class SecurityConfig {

    private static final String ADMIN = "admin";

    @Bean
    SecurityWebFilterChain securityWebFilterChain(ServerHttpSecurity http, ApiExceptionHandler problems) {
        ServerAuthenticationEntryPoint unauthenticated = (exchange, exception) -> {
            exchange.getResponse().getHeaders().set(HttpHeaders.WWW_AUTHENTICATE, challenge(exception));
            return problems.write(exchange, ApiExceptionHandler.UNAUTHENTICATED);
        };
        ServerAccessDeniedHandler forbidden =
                (exchange, exception) -> problems.write(exchange, ApiExceptionHandler.FORBIDDEN);
        return http.csrf(ServerHttpSecurity.CsrfSpec::disable)
                .httpBasic(ServerHttpSecurity.HttpBasicSpec::disable)
                .formLogin(ServerHttpSecurity.FormLoginSpec::disable)
                .logout(ServerHttpSecurity.LogoutSpec::disable)
                .requestCache(cache -> cache.requestCache(NoOpServerRequestCache.getInstance()))
                .securityContextRepository(NoOpServerSecurityContextRepository.getInstance())
                .authorizeExchange(exchanges -> exchanges
                        .pathMatchers("/actuator/health/**", "/actuator/info")
                        .permitAll()
                        // before the public reads below, which would also match /events/mine
                        .pathMatchers(HttpMethod.GET, "/api/catalog/events/mine")
                        .authenticated()
                        .pathMatchers(HttpMethod.GET, "/api/catalog/events", "/api/catalog/events/{eventId}")
                        .permitAll()
                        .pathMatchers(
                                HttpMethod.GET,
                                "/api/booking/events/{eventId}/seats",
                                "/api/booking/events/{eventId}/seats/stream")
                        .permitAll()
                        // The simulated bank app: whoever has the charge link sees and pays it, like a Pix QR code
                        .pathMatchers(HttpMethod.GET, "/api/psp/charges/{chargeId}")
                        .permitAll()
                        .pathMatchers(HttpMethod.POST, "/api/psp/charges/{chargeId}/pay")
                        .permitAll()
                        .pathMatchers("/api/psp/chaos")
                        .hasRole(ADMIN)
                        .pathMatchers("/api/**")
                        .authenticated()
                        .anyExchange()
                        .denyAll())
                .oauth2ResourceServer(server -> server.jwt(jwt -> jwt.jwtAuthenticationConverter(realmRolesConverter()))
                        .authenticationEntryPoint(unauthenticated)
                        .accessDeniedHandler(forbidden))
                .exceptionHandling(handling ->
                        handling.authenticationEntryPoint(unauthenticated).accessDeniedHandler(forbidden))
                .build();
    }

    /** Keycloak keeps realm roles in realm_access.roles; Spring checks ROLE_ authorities. */
    static Collection<GrantedAuthority> realmRoles(Jwt jwt) {
        Map<String, Object> realmAccess = jwt.getClaimAsMap("realm_access");
        if (realmAccess == null || !(realmAccess.get("roles") instanceof Collection<?> roles)) {
            return List.of();
        }
        return roles.stream()
                .map(role -> (GrantedAuthority) new SimpleGrantedAuthority("ROLE_" + role))
                .toList();
    }

    private static ReactiveJwtAuthenticationConverter realmRolesConverter() {
        ReactiveJwtAuthenticationConverter converter = new ReactiveJwtAuthenticationConverter();
        converter.setJwtGrantedAuthoritiesConverter(jwt -> Flux.fromIterable(realmRoles(jwt)));
        return converter;
    }

    /** RFC 6750: a bare challenge when the token is missing, invalid_token when one came and failed. */
    private static String challenge(AuthenticationException exception) {
        return exception instanceof OAuth2AuthenticationException ? "Bearer error=\"invalid_token\"" : "Bearer";
    }
}
