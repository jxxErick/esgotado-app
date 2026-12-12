package br.dev.erick.soldout.payment.controller;

import static br.dev.erick.soldout.payment.controller.Logins.customer;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.BDDMockito.given;
import static org.mockito.BDDMockito.willThrow;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import br.dev.erick.soldout.payment.config.SecurityConfig;
import br.dev.erick.soldout.payment.dto.PaymentResponse;
import br.dev.erick.soldout.payment.exception.InvalidWebhookException;
import br.dev.erick.soldout.payment.exception.NotFoundException;
import br.dev.erick.soldout.payment.model.PaymentMethod;
import br.dev.erick.soldout.payment.model.PaymentStatus;
import br.dev.erick.soldout.payment.model.ReceivedWebhook;
import br.dev.erick.soldout.payment.service.PaymentService;
import br.dev.erick.soldout.payment.service.WebhookService;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

@WebMvcTest({PaymentController.class, WebhookController.class})
@Import(SecurityConfig.class)
class PaymentControllerTest {

    private static final UUID CUSTOMER = UUID.randomUUID();
    private static final UUID ORDER_ID = UUID.randomUUID();
    private static final String BODY = "{\"eventId\":\"e-1\",\"type\":\"charge.paid\"}";

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private PaymentService paymentService;

    @MockitoBean
    private WebhookService webhookService;

    @Test
    void showsTheOwnerThePixCodeAndTheStatus() throws Exception {
        given(paymentService.get(ORDER_ID, CUSTOMER))
                .willReturn(new PaymentResponse(
                        UUID.randomUUID(),
                        ORDER_ID,
                        PaymentStatus.AWAITING_PAYMENT,
                        PaymentMethod.PIX,
                        new BigDecimal("297.00"),
                        "ch_1",
                        "000201...6304ABCD",
                        Instant.parse("2026-12-12T15:10:00Z"),
                        null));

        mockMvc.perform(get("/orders/{orderId}", ORDER_ID).with(customer(CUSTOMER)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("AWAITING_PAYMENT"))
                .andExpect(jsonPath("$.pixCopyPaste").value("000201...6304ABCD"))
                .andExpect(jsonPath("$.amount").value(297.00));
    }

    @Test
    void aPaymentNotThereYetIsNotFound() throws Exception {
        given(paymentService.get(ORDER_ID, CUSTOMER)).willThrow(new NotFoundException("Pagamento não encontrado."));

        mockMvc.perform(get("/orders/{orderId}", ORDER_ID).with(customer(CUSTOMER)))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.detail").value("Pagamento não encontrado."));
    }

    @Test
    void thePaymentScreenIsForLoggedInCustomers() throws Exception {
        mockMvc.perform(get("/orders/{orderId}", ORDER_ID)).andExpect(status().isUnauthorized());
        mockMvc.perform(get("/orders/{orderId}", ORDER_ID)
                        .with(jwt().authorities(new SimpleGrantedAuthority("ROLE_organizer"))))
                .andExpect(status().isForbidden());
        verifyNoInteractions(paymentService);
    }

    @Test
    void theBankNeedsNoTokenJustTheSignature() throws Exception {
        mockMvc.perform(post("/webhooks/psp")
                        .contentType(MediaType.APPLICATION_JSON)
                        .header("X-Psp-Event-Id", "e-1")
                        .header("X-Psp-Timestamp", "1765551600")
                        .header("X-Psp-Signature", "sha256=abc")
                        .content(BODY))
                .andExpect(status().isNoContent());

        // The body reaches the check exactly as sent, since the signature covers its bytes
        verify(webhookService).receive(new ReceivedWebhook("e-1", "1765551600", "sha256=abc", BODY));
    }

    @Test
    void aWebhookWithoutAValidSignatureIsUnauthorized() throws Exception {
        willThrow(new InvalidWebhookException("The signature does not match the body"))
                .given(webhookService)
                .receive(any());

        mockMvc.perform(post("/webhooks/psp")
                        .contentType(MediaType.APPLICATION_JSON)
                        .header("X-Psp-Event-Id", "e-1")
                        .header("X-Psp-Timestamp", "1765551600")
                        .header("X-Psp-Signature", "sha256=forged")
                        .content(BODY))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.type").value("urn:soldout:problem:invalid-webhook"))
                .andExpect(jsonPath("$.detail").value("Webhook sem assinatura válida."));
    }

    @Test
    void aWebhookWithoutItsHeadersIsABadRequest() throws Exception {
        mockMvc.perform(post("/webhooks/psp")
                        .contentType(MediaType.APPLICATION_JSON)
                        .header("X-Psp-Event-Id", "e-1")
                        .content(BODY))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.detail").value("Envie o cabeçalho X-Psp-Timestamp."));
        verifyNoInteractions(webhookService);
    }
}
