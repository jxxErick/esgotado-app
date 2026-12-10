package br.dev.erick.soldout.gateway.config;

import java.net.URI;
import org.springframework.boot.context.properties.ConfigurationProperties;

/** Where each service lives. The booking service is found through the load balancer instead. */
@ConfigurationProperties("soldout.gateway")
public record GatewayProperties(URI catalogUri, URI paymentUri, URI pspUri) {}
