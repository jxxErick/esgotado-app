package br.dev.erick.soldout.payment;

import br.dev.erick.soldout.payment.client.PspClient;
import java.lang.annotation.Documented;
import java.lang.annotation.ElementType;
import java.lang.annotation.Retention;
import java.lang.annotation.RetentionPolicy;
import java.lang.annotation.Target;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.bean.override.mockito.MockitoBean;

/**
 * The service on a real port with Postgres and Kafka in containers, and the bank played by a mock of its port (the
 * HTTP side has its own test). Every integration test shares this one context, so the containers start once. The
 * retry jobs wait an hour here: the tests that need them run them by hand.
 */
@Target(ElementType.TYPE)
@Retention(RetentionPolicy.RUNTIME)
@Documented
@SpringBootTest(
        webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT,
        properties = {
            "soldout.psp.api-key=test-api-key",
            "soldout.psp.webhook-secret=test-webhook-secret",
            "soldout.payment.retry-interval=1h"
        })
@AutoConfigureMockMvc
@Import(TestcontainersConfiguration.class)
@MockitoBean(types = PspClient.class)
public @interface IntegrationTest {}
