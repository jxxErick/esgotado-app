package br.dev.erick.soldout.catalog.config;

import org.springframework.context.annotation.Configuration;
import org.springframework.scheduling.annotation.EnableScheduling;

/** The outbox relay and its cleanup run on a schedule. */
@Configuration
@EnableScheduling
public class SchedulingConfig {}
