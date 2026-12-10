package br.dev.erick.soldout.gateway.config;

import org.springframework.cloud.gateway.route.RouteLocator;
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

    @Bean
    RouteLocator routes(RouteLocatorBuilder builder, GatewayProperties properties) {
        return builder.routes()
                .route(
                        "catalog",
                        route -> route.path("/api/catalog/**")
                                .filters(filter -> filter.rewritePath("/api/catalog/?(?<path>.*)", "/${path}"))
                                .uri(properties.catalogUri()))
                .route(
                        "booking",
                        route -> route.path("/api/booking/**")
                                .filters(filter -> filter.rewritePath("/api/booking/?(?<path>.*)", "/${path}"))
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
}
