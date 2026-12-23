package br.dev.erick.soldout.booking.config;

import org.springframework.boot.task.ThreadPoolTaskSchedulerBuilder;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.scheduling.annotation.EnableScheduling;
import org.springframework.scheduling.concurrent.ThreadPoolTaskScheduler;

/** The hold expiration, the waiting room admissions, the live map keep-alive, the outbox and the ticket e-mails. */
@Configuration
@EnableScheduling
public class SchedulingConfig {

    /**
     * A thread for each job. With virtual threads on, Spring Boot's own scheduler runs every fixed-delay job on one
     * thread, and a relay waiting for Kafka would hold the waiting room, the expirations and the live maps.
     */
    @Bean
    ThreadPoolTaskScheduler taskScheduler(ThreadPoolTaskSchedulerBuilder builder) {
        return builder.build();
    }
}
