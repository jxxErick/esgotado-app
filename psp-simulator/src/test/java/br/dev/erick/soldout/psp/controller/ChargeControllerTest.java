package br.dev.erick.soldout.psp.controller;

import static br.dev.erick.soldout.psp.PspFixtures.API_KEY;
import static br.dev.erick.soldout.psp.PspFixtures.NOW;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import br.dev.erick.soldout.psp.dto.ChargeResponse;
import br.dev.erick.soldout.psp.dto.CreateChargeRequest;
import br.dev.erick.soldout.psp.dto.RefundResponse;
import br.dev.erick.soldout.psp.exception.ChargeAlreadyPaidException;
import br.dev.erick.soldout.psp.exception.UnauthorizedException;
import br.dev.erick.soldout.psp.model.ChargeMethod;
import br.dev.erick.soldout.psp.model.ChargeStatus;
import br.dev.erick.soldout.psp.service.ChargeService;
import java.math.BigDecimal;
import java.time.Duration;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

@WebMvcTest(ChargeController.class)
class ChargeControllerTest {

    private static final UUID CHARGE_ID = UUID.randomUUID();
    private static final String BODY = """
            {"reference": "order-1", "amount": 396.00, "method": "PIX"}
            """;
    private static final ChargeResponse CHARGE = new ChargeResponse(
            CHARGE_ID,
            "order-1",
            ChargeMethod.PIX,
            new BigDecimal("396.00"),
            ChargeStatus.PENDING,
            "00020101021226...6304ABCD",
            "Esgotado Ingressos",
            NOW,
            NOW.plus(Duration.ofMinutes(15)),
            null);

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private ChargeService charges;

    @Test
    void createsACharge() throws Exception {
        when(charges.create(eq(API_KEY), eq("key-1"), any(CreateChargeRequest.class)))
                .thenReturn(CHARGE);

        mockMvc.perform(post("/charges")
                        .header("X-Api-Key", API_KEY)
                        .header("Idempotency-Key", "key-1")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(BODY))
                .andExpect(status().isCreated())
                .andExpect(header().string("Location", "/charges/" + CHARGE_ID))
                .andExpect(jsonPath("$.chargeId").value(CHARGE_ID.toString()))
                .andExpect(jsonPath("$.pixCopyPaste").value(CHARGE.pixCopyPaste()));
    }

    @Test
    void saysWhichHeaderIsMissing() throws Exception {
        mockMvc.perform(post("/charges")
                        .header("Idempotency-Key", "key-1")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(BODY))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.type").value("urn:soldout:problem:missing-header"))
                .andExpect(jsonPath("$.detail").value("Envie o cabeçalho X-Api-Key."));
        verifyNoInteractions(charges);
    }

    @Test
    void pointsToTheInvalidFields() throws Exception {
        mockMvc.perform(post("/charges")
                        .header("X-Api-Key", API_KEY)
                        .header("Idempotency-Key", "key-1")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"reference": "order-1", "amount": 0}
                                """))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.fields.amount").exists())
                .andExpect(jsonPath("$.fields.method").exists());
    }

    @Test
    void answersUnauthorizedForAWrongKey() throws Exception {
        when(charges.cancel("wrong-key", CHARGE_ID)).thenThrow(new UnauthorizedException("Chave de API inválida."));

        mockMvc.perform(post("/charges/{id}/cancel", CHARGE_ID).header("X-Api-Key", "wrong-key"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.type").value("urn:soldout:problem:unauthorized"));
    }

    @Test
    void paysWithoutAKeyLikeTheBanksApp() throws Exception {
        when(charges.pay(CHARGE_ID)).thenReturn(CHARGE);

        mockMvc.perform(post("/charges/{id}/pay", CHARGE_ID)).andExpect(status().isOk());

        verify(charges).pay(CHARGE_ID);
    }

    @Test
    void tellsThatTheChargeWasAlreadyPaid() throws Exception {
        when(charges.pay(CHARGE_ID)).thenThrow(new ChargeAlreadyPaidException());

        mockMvc.perform(post("/charges/{id}/pay", CHARGE_ID))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.type").value("urn:soldout:problem:charge-already-paid"))
                .andExpect(jsonPath("$.detail").value("Essa cobrança já foi paga."));
    }

    @Test
    void showsACharge() throws Exception {
        when(charges.get(CHARGE_ID)).thenReturn(CHARGE);

        mockMvc.perform(get("/charges/{id}", CHARGE_ID))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("PENDING"))
                .andExpect(jsonPath("$.merchantName").value("Esgotado Ingressos"));
    }

    @Test
    void refundsACharge() throws Exception {
        UUID refundId = UUID.randomUUID();
        when(charges.refund(API_KEY, CHARGE_ID, "refund-1"))
                .thenReturn(new RefundResponse(refundId, CHARGE_ID, new BigDecimal("396.00"), NOW));

        mockMvc.perform(post("/charges/{id}/refunds", CHARGE_ID)
                        .header("X-Api-Key", API_KEY)
                        .header("Idempotency-Key", "refund-1"))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.refundId").value(refundId.toString()));
    }
}
