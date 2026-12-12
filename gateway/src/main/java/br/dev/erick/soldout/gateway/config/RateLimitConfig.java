package br.dev.erick.soldout.gateway.config;

import br.dev.erick.soldout.gateway.exception.TooManyRequestsException;
import java.time.Duration;
import org.springframework.cloud.gateway.filter.GatewayFilter;
import org.springframework.cloud.gateway.filter.ratelimit.RedisRateLimiter;
import org.springframework.cloud.gateway.route.Route;
import org.springframework.cloud.gateway.support.ServerWebExchangeUtils;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpStatus;
import org.springframework.web.server.ResponseStatusException;
import org.springframework.web.server.ServerWebExchange;
import reactor.core.publisher.Mono;

/**
 * Per-user rate limit on the routes that face a rush (docs/02-design.md §10). The token buckets live in Redis, keyed
 * by route and by the token's subject, so every gateway instance shares them. If Redis fails, the limiter lets the
 * request through: a slow limit beats a sale that stops.
 */
@Configuration
public class RateLimitConfig {

    /** At least one token comes back every second, so a second is always enough to wait. */
    private static final Duration RETRY_AFTER = Duration.ofSeconds(1);

    @Bean
    RedisRateLimiter userRateLimiter(GatewayProperties properties) {
        GatewayProperties.RateLimit limit = properties.rateLimit();
        return new RedisRateLimiter(limit.replenishRate(), limit.burstCapacity(), 1);
    }

    /**
     * Spends a token of the user's bucket for this route, or answers 429 with Problem Details. Runs only on
     * authenticated routes, so a request without a user never gets here.
     */
    @Bean
    GatewayFilter userRateLimit(RedisRateLimiter userRateLimiter) {
        return (exchange, chain) -> exchange.getPrincipal()
                .switchIfEmpty(Mono.error(() -> new ResponseStatusException(HttpStatus.UNAUTHORIZED)))
                .flatMap(user -> userRateLimiter.isAllowed(routeId(exchange), user.getName()))
                .flatMap(verdict -> {
                    exchange.getResponse().getHeaders().setAll(verdict.getHeaders());
                    return verdict.isAllowed()
                            ? chain.filter(exchange)
                            : Mono.error(new TooManyRequestsException(RETRY_AFTER));
                });
    }

    private static String routeId(ServerWebExchange exchange) {
        Route route = exchange.getRequiredAttribute(ServerWebExchangeUtils.GATEWAY_ROUTE_ATTR);
        return route.getId();
    }
}
