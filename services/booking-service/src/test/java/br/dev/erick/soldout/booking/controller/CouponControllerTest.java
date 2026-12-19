package br.dev.erick.soldout.booking.controller;

import static br.dev.erick.soldout.booking.controller.Logins.customer;
import static br.dev.erick.soldout.booking.controller.Logins.organizer;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import br.dev.erick.soldout.booking.config.SecurityConfig;
import br.dev.erick.soldout.booking.dto.CouponResponse;
import br.dev.erick.soldout.booking.dto.CreateCouponRequest;
import br.dev.erick.soldout.booking.exception.ConflictException;
import br.dev.erick.soldout.booking.service.CouponService;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;

@WebMvcTest(CouponController.class)
@Import(SecurityConfig.class)
class CouponControllerTest {

    private static final UUID ORGANIZER = UUID.randomUUID();
    private static final UUID EVENT_ID = UUID.randomUUID();
    private static final Instant NOW = Instant.parse("2026-12-19T15:00:00Z");

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private CouponService couponService;

    @Test
    void createsTheCouponForTheOrganizerInTheToken() throws Exception {
        when(couponService.create(eq(EVENT_ID), eq(ORGANIZER), any(CreateCouponRequest.class)))
                .thenReturn(new CouponResponse("ESGOTADO10", 10, 50, 0, NOW));

        mockMvc.perform(create("""
                        {"code":"esgotado10","percentOff":10,"maxUses":50}
                        """).with(organizer(ORGANIZER)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.code").value("ESGOTADO10"))
                .andExpect(jsonPath("$.used").value(0));
        verify(couponService).create(EVENT_ID, ORGANIZER, new CreateCouponRequest("esgotado10", 10, 50));
    }

    @Test
    void pointsToEachFieldOutOfBounds() throws Exception {
        mockMvc.perform(create("""
                        {"code":"meu cupom","percentOff":95,"maxUses":0}
                        """).with(organizer(ORGANIZER)))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.fields.code").value("use de 3 a 20 letras ou números, sem espaço"))
                .andExpect(jsonPath("$.fields.percentOff").exists())
                .andExpect(jsonPath("$.fields.maxUses").exists());
        verifyNoInteractions(couponService);
    }

    @Test
    void saysTheCodeIsTaken() throws Exception {
        when(couponService.create(any(), any(), any()))
                .thenThrow(new ConflictException("Este evento já tem o cupom ESGOTADO10."));

        mockMvc.perform(create("""
                        {"code":"ESGOTADO10","percentOff":10,"maxUses":50}
                        """).with(organizer(ORGANIZER)))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.detail").value("Este evento já tem o cupom ESGOTADO10."));
    }

    @Test
    void listsTheCouponsOfTheEvent() throws Exception {
        when(couponService.list(EVENT_ID, ORGANIZER))
                .thenReturn(List.of(new CouponResponse("ESGOTADO10", 10, 50, 7, NOW)));

        mockMvc.perform(get("/events/{eventId}/coupons", EVENT_ID).with(organizer(ORGANIZER)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].code").value("ESGOTADO10"))
                .andExpect(jsonPath("$[0].used").value(7));
    }

    @Test
    void keepsBuyersOut() throws Exception {
        mockMvc.perform(get("/events/{eventId}/coupons", EVENT_ID).with(customer(UUID.randomUUID())))
                .andExpect(status().isForbidden());
        mockMvc.perform(create("""
                        {"code":"ESGOTADO10","percentOff":10,"maxUses":50}
                        """).with(customer(UUID.randomUUID()))).andExpect(status().isForbidden());
        verifyNoInteractions(couponService);
    }

    private static MockHttpServletRequestBuilder create(String body) {
        return post("/events/{eventId}/coupons", EVENT_ID)
                .contentType(MediaType.APPLICATION_JSON)
                .content(body);
    }
}
