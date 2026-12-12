package br.dev.erick.soldout.payment.config;

import org.springframework.context.annotation.Configuration;
import org.springframework.scheduling.annotation.EnableScheduling;

/** The outbox relay and the retries of charges and refunds the bank did not take. */
@Configuration
@EnableScheduling
public class SchedulingConfig {}
