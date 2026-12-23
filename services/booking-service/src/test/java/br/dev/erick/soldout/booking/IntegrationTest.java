package br.dev.erick.soldout.booking;

import java.lang.annotation.Documented;
import java.lang.annotation.ElementType;
import java.lang.annotation.Retention;
import java.lang.annotation.RetentionPolicy;
import java.lang.annotation.Target;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Import;

/**
 * The service on a real port with Postgres, Kafka and Redis in containers. Every integration test shares this one
 * context, so the containers start once. The expiration, admission and e-mail jobs wait an hour here: the tests that
 * need them run them themselves, so nothing happens behind another test's back.
 */
@Target(ElementType.TYPE)
@Retention(RetentionPolicy.RUNTIME)
@Documented
@SpringBootTest(
        webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT,
        properties = {
            "soldout.booking.expiration-interval=1h",
            "soldout.waiting-room.admission-tick=1h",
            "soldout.ticket-email.send-interval=1h",
            "soldout.waiting-room.pass-secret=test-queue-pass-secret-at-least-32-chars"
        })
@AutoConfigureMockMvc
@Import(TestcontainersConfiguration.class)
public @interface IntegrationTest {}
