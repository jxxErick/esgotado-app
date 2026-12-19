package br.dev.erick.soldout.booking.controller;

import static org.assertj.core.api.Assertions.assertThat;
import static org.junit.jupiter.params.provider.Arguments.arguments;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;

import br.dev.erick.soldout.booking.config.BookingProperties;
import br.dev.erick.soldout.booking.config.SecurityConfig;
import br.dev.erick.soldout.booking.service.CheckInService;
import br.dev.erick.soldout.booking.service.CouponService;
import br.dev.erick.soldout.booking.service.HoldService;
import br.dev.erick.soldout.booking.service.OrderService;
import br.dev.erick.soldout.booking.service.SalesReportService;
import br.dev.erick.soldout.booking.service.SeatMapService;
import br.dev.erick.soldout.booking.service.SeatMapStreamService;
import br.dev.erick.soldout.booking.service.TicketService;
import br.dev.erick.soldout.booking.service.WaitingRoomService;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.Arguments;
import org.junit.jupiter.params.provider.MethodSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.MediaType;
import org.springframework.mock.web.MockHttpServletResponse;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.test.web.servlet.request.MockMvcRequestBuilders;
import org.springframework.web.servlet.mvc.method.RequestMappingInfo;
import org.springframework.web.servlet.mvc.method.annotation.RequestMappingHandlerMapping;

/**
 * Every route against every role (RNF07). The table is the security contract of the service, and a route missing from
 * it breaks the build. A role the route allows gets past security, whatever the service answers next; any other role
 * gets 403, and a call without a token gets 401 unless the route is public, both as problem details.
 */
@WebMvcTest
@Import(SecurityConfig.class)
@EnableConfigurationProperties(BookingProperties.class)
@MockitoBean(
        types = {
            CheckInService.class,
            CouponService.class,
            HoldService.class,
            OrderService.class,
            SalesReportService.class,
            SeatMapService.class,
            SeatMapStreamService.class,
            TicketService.class,
            WaitingRoomService.class
        })
class RouteSecurityTest {

    private static final List<String> ROLES = List.of("customer", "organizer", "gate", "admin");

    private static final List<Route> ROUTES = List.of(
            Route.open(HttpMethod.GET, "/events/{eventId}/seats"),
            Route.open(HttpMethod.GET, "/events/{eventId}/seats/stream"),
            Route.only("customer", HttpMethod.POST, "/holds"),
            Route.only("customer", HttpMethod.GET, "/holds/{holdId}"),
            Route.only("customer", HttpMethod.DELETE, "/holds/{holdId}"),
            Route.only("customer", HttpMethod.POST, "/orders"),
            Route.only("customer", HttpMethod.GET, "/orders"),
            Route.only("customer", HttpMethod.GET, "/orders/{orderId}"),
            Route.only("customer", HttpMethod.GET, "/tickets"),
            Route.only("customer", HttpMethod.POST, "/waiting-room/{eventId}/join"),
            Route.only("customer", HttpMethod.GET, "/waiting-room/{eventId}"),
            Route.only("organizer", HttpMethod.GET, "/events/{eventId}/sales"),
            Route.only("organizer", HttpMethod.POST, "/events/{eventId}/coupons"),
            Route.only("organizer", HttpMethod.GET, "/events/{eventId}/coupons"),
            Route.only("gate", HttpMethod.POST, "/check-ins"),
            Route.only("gate", HttpMethod.GET, "/check-ins/events"));

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    @Qualifier("requestMappingHandlerMapping")
    private RequestMappingHandlerMapping handlerMapping;

    @Test
    void coversEveryRouteOfTheService() {
        Set<String> mapped = handlerMapping.getHandlerMethods().entrySet().stream()
                .filter(handler ->
                        handler.getValue().getBeanType().getPackageName().startsWith("br.dev.erick.soldout"))
                .flatMap(handler -> routesOf(handler.getKey()))
                .collect(Collectors.toSet());

        assertThat(ROUTES).extracting(Route::toString).containsExactlyInAnyOrderElementsOf(mapped);
    }

    static Stream<Route> routes() {
        return ROUTES.stream();
    }

    static Stream<Arguments> everyRouteWithEveryRole() {
        return ROUTES.stream().flatMap(route -> ROLES.stream().map(role -> arguments(route, role)));
    }

    @ParameterizedTest(name = "{0} as {1}")
    @MethodSource("everyRouteWithEveryRole")
    void letsInOnlyTheRolesOfTheRoute(Route route, String role) throws Exception {
        MockHttpServletResponse response = mockMvc.perform(route.request()
                        .with(jwt().jwt(token -> token.subject(UUID.randomUUID().toString()))
                                .authorities(new SimpleGrantedAuthority("ROLE_" + role))))
                .andReturn()
                .getResponse();

        if (route.allows(role)) {
            assertThat(response.getStatus()).isNotIn(401, 403).isLessThan(500);
        } else {
            assertThat(response.getStatus()).isEqualTo(403);
            assertThat(response.getContentType()).startsWith(MediaType.APPLICATION_PROBLEM_JSON_VALUE);
            assertThat(response.getContentAsString()).contains("urn:soldout:problem:forbidden");
        }
    }

    @ParameterizedTest(name = "{0}")
    @MethodSource("routes")
    void asksForATokenUnlessTheRouteIsPublic(Route route) throws Exception {
        MockHttpServletResponse response =
                mockMvc.perform(route.request()).andReturn().getResponse();

        if (route.isPublic()) {
            assertThat(response.getStatus()).isNotIn(401, 403).isLessThan(500);
        } else {
            assertThat(response.getStatus()).isEqualTo(401);
            assertThat(response.getHeader(HttpHeaders.WWW_AUTHENTICATE)).startsWith("Bearer");
            assertThat(response.getContentAsString()).contains("urn:soldout:problem:unauthenticated");
        }
    }

    private static Stream<String> routesOf(RequestMappingInfo mapping) {
        return mapping.getMethodsCondition().getMethods().stream()
                .flatMap(method -> mapping.getPatternValues().stream().map(path -> method + " " + path));
    }

    /** A route and the roles that may call it; no roles at all means anyone, logged in or not. */
    record Route(HttpMethod method, String path, Set<String> roles) {

        static Route open(HttpMethod method, String path) {
            return new Route(method, path, Set.of());
        }

        static Route only(String role, HttpMethod method, String path) {
            return new Route(method, path, Set.of(role));
        }

        boolean isPublic() {
            return roles.isEmpty();
        }

        boolean allows(String role) {
            return isPublic() || roles.contains(role);
        }

        /** Path variables become random ids; a body, if any, is empty, so the request stops at validation. */
        MockHttpServletRequestBuilder request() {
            String uri = path.replaceAll("\\{[^}]+}", UUID.randomUUID().toString());
            MockHttpServletRequestBuilder request = MockMvcRequestBuilders.request(method, uri);
            return method.equals(HttpMethod.POST) || method.equals(HttpMethod.PUT)
                    ? request.contentType(MediaType.APPLICATION_JSON).content("{}")
                    : request;
        }

        @Override
        public String toString() {
            return method + " " + path;
        }
    }
}
