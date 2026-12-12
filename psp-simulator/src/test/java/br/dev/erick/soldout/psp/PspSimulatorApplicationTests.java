package br.dev.erick.soldout.psp;

import static br.dev.erick.soldout.psp.PspFixtures.API_KEY;
import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.timeout;
import static org.mockito.Mockito.verify;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import br.dev.erick.soldout.psp.client.WebhookClient;
import br.dev.erick.soldout.psp.model.SignedWebhook;
import com.jayway.jsonpath.JsonPath;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

@SpringBootTest(
        properties = {
            "soldout.psp.api-key=" + PspFixtures.API_KEY,
            "soldout.psp.webhook-secret=" + PspFixtures.WEBHOOK_SECRET,
            "soldout.psp.card-processing-delay=0s"
        })
@AutoConfigureMockMvc
class PspSimulatorApplicationTests {

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private WebhookClient webhookClient;

    @Test
    void startsAndAnswersHealth() throws Exception {
        mockMvc.perform(get("/actuator/health/readiness"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("UP"));
    }

    @Test
    void answersAnUnknownRouteInPortuguese() throws Exception {
        mockMvc.perform(get("/nothing-here"))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.title").value("Não encontrado"));
    }

    @Test
    void chargesAPixThePayerPaysAndTellsTheMerchant() throws Exception {
        String chargeId = create("pix-key", "PIX");

        mockMvc.perform(post("/charges/{id}/pay", chargeId))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("PAID"));
        mockMvc.perform(post("/charges/{id}/pay", chargeId))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.type").value("urn:soldout:problem:charge-already-paid"));

        assertThat(webhookFor(chargeId).body()).contains("\"type\":\"charge.paid\"");
    }

    @Test
    void answersACardChargeByItself() throws Exception {
        String chargeId = create("card-key", "CARD");

        assertThat(webhookFor(chargeId).body()).contains("\"type\":\"charge.paid\"");
        mockMvc.perform(get("/charges/{id}", chargeId))
                .andExpect(jsonPath("$.status").value("PAID"));
    }

    private String create(String idempotencyKey, String method) throws Exception {
        String body = mockMvc.perform(post("/charges")
                        .header("X-Api-Key", API_KEY)
                        .header("Idempotency-Key", idempotencyKey)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"reference": "order-%s", "amount": 396.00, "method": "%s"}
                                """.formatted(idempotencyKey, method)))
                .andExpect(status().isCreated())
                .andReturn()
                .getResponse()
                .getContentAsString();
        return JsonPath.read(body, "$.chargeId");
    }

    private SignedWebhook webhookFor(String chargeId) {
        ArgumentCaptor<SignedWebhook> webhooks = ArgumentCaptor.forClass(SignedWebhook.class);
        verify(webhookClient, timeout(5_000).atLeastOnce()).deliver(webhooks.capture());
        return webhooks.getAllValues().stream()
                .filter(webhook -> webhook.body().contains(chargeId))
                .findFirst()
                .orElseThrow();
    }
}
