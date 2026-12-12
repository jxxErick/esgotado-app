package br.dev.erick.soldout.gateway.config;

import java.net.URI;
import org.springframework.boot.context.properties.ConfigurationProperties;

/**
 * Where each service lives (the booking service is found through the load balancer instead) and how hard each user may
 * hit the routes that face a rush.
 */
@ConfigurationProperties("soldout.gateway")
public record GatewayProperties(URI catalogUri, URI paymentUri, URI pspUri, RateLimit rateLimit) {

    /**
     * A token bucket per user and route.
     *
     * @param replenishRate tokens added back every second, which is the steady rate a user keeps
     * @param burstCapacity the most tokens a bucket holds, which is the burst a user gets after a pause
     */
    public record RateLimit(int replenishRate, int burstCapacity) {}
}
