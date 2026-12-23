package br.dev.erick.soldout.booking.config;

import static java.util.concurrent.TimeUnit.SECONDS;
import static org.assertj.core.api.Assertions.assertThat;

import com.tngtech.archunit.core.importer.ClassFileImporter;
import com.tngtech.archunit.core.importer.ImportOption;
import java.util.concurrent.CountDownLatch;
import org.junit.jupiter.api.Test;
import org.springframework.boot.autoconfigure.AutoConfigurations;
import org.springframework.boot.autoconfigure.task.TaskSchedulingAutoConfiguration;
import org.springframework.boot.test.context.ConfigDataApplicationContextInitializer;
import org.springframework.boot.test.context.runner.ApplicationContextRunner;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.scheduling.concurrent.ThreadPoolTaskScheduler;

/** With the service's own application.yml, virtual threads included: they are what puts the jobs on one thread. */
class SchedulingConfigTest {

    private final ApplicationContextRunner service = new ApplicationContextRunner()
            .withInitializer(new ConfigDataApplicationContextInitializer())
            .withConfiguration(AutoConfigurations.of(TaskSchedulingAutoConfiguration.class))
            .withUserConfiguration(SchedulingConfig.class);

    @Test
    void aSlowJobDoesNotHoldTheOthers() {
        service.withBean(SlowAndQuickJobs.class).run(context -> {
            SlowAndQuickJobs jobs = context.getBean(SlowAndQuickJobs.class);
            try {
                assertThat(jobs.slowStarted.await(5, SECONDS)).isTrue();
                assertThat(jobs.quickRoundsMeanwhile.await(5, SECONDS))
                        .as("the quick job runs while the slow one is waiting")
                        .isTrue();
            } finally {
                jobs.slowMayEnd.countDown();
            }
        });
    }

    @Test
    void everyJobOfTheServiceHasItsOwnThread() {
        long jobs = new ClassFileImporter()
                        .withImportOption(ImportOption.Predefined.DO_NOT_INCLUDE_TESTS)
                        .importPackages("br.dev.erick.soldout.booking")
                        .stream()
                        .flatMap(type -> type.getMethods().stream())
                        .filter(method -> method.isAnnotatedWith(Scheduled.class))
                        .count();

        service.run(context -> assertThat(context.getBean(ThreadPoolTaskScheduler.class)
                        .getScheduledThreadPoolExecutor()
                        .getCorePoolSize())
                .as("spring.task.scheduling.pool.size")
                .isEqualTo((int) jobs));
    }

    static class SlowAndQuickJobs {

        private final CountDownLatch slowStarted = new CountDownLatch(1);
        private final CountDownLatch slowMayEnd = new CountDownLatch(1);
        private final CountDownLatch quickRoundsMeanwhile = new CountDownLatch(3);

        @Scheduled(fixedDelay = 10)
        void slow() throws InterruptedException {
            slowStarted.countDown();
            slowMayEnd.await();
        }

        @Scheduled(fixedDelay = 10)
        void quick() {
            if (slowStarted.getCount() == 0) {
                quickRoundsMeanwhile.countDown();
            }
        }
    }
}
