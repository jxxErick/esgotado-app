package br.dev.erick.soldout.booking.config;

import org.springframework.context.annotation.Configuration;
import org.springframework.scheduling.annotation.EnableScheduling;

/** The hold expiration job, the waiting room admissions and the live map keep-alive. */
@Configuration
@EnableScheduling
public class SchedulingConfig {}
