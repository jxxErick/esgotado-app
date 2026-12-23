package br.dev.erick.soldout.payment.config;

import org.springframework.boot.task.ThreadPoolTaskSchedulerBuilder;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.scheduling.annotation.EnableScheduling;
import org.springframework.scheduling.concurrent.ThreadPoolTaskScheduler;

/** The outbox relay and the retries of charges and refunds the bank did not take. */
@Configuration
@EnableScheduling
public class SchedulingConfig {

    /**
     * A thread for each job. With virtual threads on, Spring Boot's own scheduler runs every fixed-delay job on one
     * thread, and a slow bank in the retries would hold the relay, and with it the news of payments already approved.
     */
    @Bean
    ThreadPoolTaskScheduler taskScheduler(ThreadPoolTaskSchedulerBuilder builder) {
        return builder.build();
    }
}
