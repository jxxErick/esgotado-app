package br.dev.erick.soldout.booking.config;

import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpMethod;
import org.springframework.http.MediaType;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configurers.AbstractHttpConfigurer;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.core.GrantedAuthority;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationConverter;
import org.springframework.security.oauth2.server.resource.web.BearerTokenAuthenticationEntryPoint;
import org.springframework.security.oauth2.server.resource.web.access.BearerTokenAccessDeniedHandler;
import org.springframework.security.web.SecurityFilterChain;

/** Stateless resource server: Keycloak signs the token, this service checks it again (docs/02-design.md §9). */
@Configuration
public class SecurityConfig {

    private static final String CUSTOMER = "customer";
    private static final String ORGANIZER = "organizer";
    private static final String GATE = "gate";

    private static final String UNAUTHENTICATED = """
            {"type":"urn:soldout:problem:unauthenticated","title":"Não autenticado","status":401,\
            "detail":"Entre na sua conta para continuar."}""";

    private static final String FORBIDDEN = """
            {"type":"urn:soldout:problem:forbidden","title":"Acesso negado","status":403,\
            "detail":"Sua conta não tem permissão para isso."}""";

    @Bean
    SecurityFilterChain securityFilterChain(HttpSecurity http) throws Exception {
        BearerTokenAuthenticationEntryPoint bearerEntryPoint = new BearerTokenAuthenticationEntryPoint();
        BearerTokenAccessDeniedHandler bearerAccessDenied = new BearerTokenAccessDeniedHandler();
        return http.csrf(AbstractHttpConfigurer::disable)
                .sessionManagement(session -> session.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
                .authorizeHttpRequests(requests -> requests.requestMatchers("/actuator/health/**", "/actuator/info")
                        .permitAll()
                        // The seat map and its live stream are public, like the showcase
                        .requestMatchers(HttpMethod.GET, "/events/{eventId}/seats", "/events/{eventId}/seats/stream")
                        .permitAll()
                        .requestMatchers("/holds", "/holds/**", "/orders", "/orders/**", "/tickets", "/waiting-room/**")
                        .hasRole(CUSTOMER)
                        // The service also checks that the event is the organizer's own (RF06)
                        .requestMatchers(HttpMethod.GET, "/events/{eventId}/sales")
                        .hasRole(ORGANIZER)
                        .requestMatchers("/events/{eventId}/coupons")
                        .hasRole(ORGANIZER)
                        .requestMatchers("/check-ins", "/check-ins/**")
                        .hasRole(GATE)
                        .anyRequest()
                        .authenticated())
                .oauth2ResourceServer(server -> server.jwt(jwt -> jwt.jwtAuthenticationConverter(realmRolesConverter()))
                        .authenticationEntryPoint((request, response, exception) -> {
                            bearerEntryPoint.commence(request, response, exception);
                            writeProblem(response, UNAUTHENTICATED);
                        })
                        .accessDeniedHandler((request, response, exception) -> {
                            bearerAccessDenied.handle(request, response, exception);
                            writeProblem(response, FORBIDDEN);
                        }))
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

    private static JwtAuthenticationConverter realmRolesConverter() {
        JwtAuthenticationConverter converter = new JwtAuthenticationConverter();
        converter.setJwtGrantedAuthoritiesConverter(SecurityConfig::realmRoles);
        return converter;
    }

    private static void writeProblem(HttpServletResponse response, String problem) throws IOException {
        response.setContentType(MediaType.APPLICATION_PROBLEM_JSON_VALUE);
        response.setCharacterEncoding("UTF-8");
        response.getWriter().write(problem);
    }
}
