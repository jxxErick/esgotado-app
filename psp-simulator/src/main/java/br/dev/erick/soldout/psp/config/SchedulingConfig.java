package br.dev.erick.soldout.psp.config;

import org.springframework.context.annotation.Configuration;
import org.springframework.scheduling.annotation.EnableScheduling;

/** Expiring Pix charges, answering cards and delivering webhooks run on a schedule. */
@Configuration
@EnableScheduling
public class SchedulingConfig {}
