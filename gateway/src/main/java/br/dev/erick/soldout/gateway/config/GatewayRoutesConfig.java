package br.dev.erick.soldout.gateway.config;

import java.net.ConnectException;
import java.net.NoRouteToHostException;
import java.net.UnknownHostException;
import org.springframework.cloud.gateway.filter.GatewayFilter;
import org.springframework.cloud.gateway.route.RouteLocator;
import org.springframework.cloud.gateway.route.builder.GatewayFilterSpec;
import org.springframework.cloud.gateway.route.builder.RouteLocatorBuilder;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpMethod;

/**
 * Everything outside lives under /api/&lt;service&gt;/; inside the service the path has no prefix (docs/02-design.md
 * §10). Catalog and booking are open as a whole, since each checks its own roles. Payments and the bank are an
 * allowlist: the webhook, charge creation, cancel and refunds are only reachable on the internal network.
 */
@Configuration
public class GatewayRoutesConfig {

    private static final String BOOKING_SERVICE = "lb://booking-service";

    /** Before the route filters, so a retry on the other instance does not spend a second token. */
    private static final int RATE_LIMIT_ORDER = -1;

    /** The rush routes come before the booking catch-all. */
    private static final int BEFORE_CATCH_ALL = -1;

    @Bean
    RouteLocator routes(RouteLocatorBuilder builder, GatewayProperties properties, GatewayFilter userRateLimit) {
        return builder.routes()
                .route(
                        "catalog",
                        route -> route.path("/api/catalog/**")
                                .filters(filter -> filter.rewritePath("/api/catalog/?(?<path>.*)", "/${path}"))
                                .uri(properties.catalogUri()))
                .route(
                        "booking-holds",
                        route -> route.order(BEFORE_CATCH_ALL)
                                .method(HttpMethod.POST)
                                .and()
                                .path("/api/booking/holds")
                                .filters(filter -> booking(filter.filter(userRateLimit, RATE_LIMIT_ORDER)))
                                .uri(BOOKING_SERVICE))
                .route(
                        "booking-waiting-room",
                        route -> route.order(BEFORE_CATCH_ALL)
                                .path("/api/booking/waiting-room/**")
                                .filters(filter -> booking(filter.filter(userRateLimit, RATE_LIMIT_ORDER)))
                                .uri(BOOKING_SERVICE))
                .route(
                        "booking",
                        route -> route.path("/api/booking/**")
                                .filters(GatewayRoutesConfig::booking)
                                .uri(BOOKING_SERVICE))
                .route(
                        "payment-status",
                        route -> route.method(HttpMethod.GET)
                                .and()
                                .path("/api/payments/orders/{orderId}")
                                .filters(filter -> filter.rewritePath("/api/payments/(?<path>.*)", "/${path}"))
                                .uri(properties.paymentUri()))
                .route(
                        "bank-charge",
                        route -> route.method(HttpMethod.GET)
                                .and()
                                .path("/api/psp/charges/{chargeId}")
                                .filters(filter -> filter.rewritePath("/api/psp/(?<path>.*)", "/${path}"))
                                .uri(properties.pspUri()))
                .route(
                        "bank-pay",
                        route -> route.method(HttpMethod.POST)
                                .and()
                                .path("/api/psp/charges/{chargeId}/pay")
                                .filters(filter -> filter.rewritePath("/api/psp/(?<path>.*)", "/${path}"))
                                .uri(properties.pspUri()))
                .route(
                        "bank-chaos",
                        route -> route.method(HttpMethod.GET, HttpMethod.PUT)
                                .and()
                                .path("/api/psp/chaos")
                                .filters(filter -> filter.rewritePath("/api/psp/(?<path>.*)", "/${path}"))
                                .uri(properties.pspUri()))
                .build();
    }

    /**
     * Booking runs on two instances. A connection that could not be opened (refused, timed out, or a stopped container
     * whose name no longer resolves) never reached the service, so it is safe to try the other instance whatever the
     * method; a request that did reach one is never sent twice.
     */
    private static GatewayFilterSpec booking(GatewayFilterSpec filter) {
        return filter.rewritePath("/api/booking/?(?<path>.*)", "/${path}")
                .retry(retry -> retry.setRetries(1)
                        .setMethods(
                                HttpMethod.GET, HttpMethod.POST, HttpMethod.PUT, HttpMethod.PATCH, HttpMethod.DELETE)
                        .setSeries()
                        .setExceptions(
                                ConnectException.class, UnknownHostException.class, NoRouteToHostException.class));
    }
}
