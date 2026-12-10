package br.dev.erick.soldout.catalog.controller;

import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import br.dev.erick.soldout.catalog.config.SecurityConfig;
import br.dev.erick.soldout.catalog.dto.EventDetailResponse;
import br.dev.erick.soldout.catalog.dto.EventDetailResponse.SectorDetail;
import br.dev.erick.soldout.catalog.dto.ShowcaseEventResponse;
import br.dev.erick.soldout.catalog.dto.ShowcasePageResponse;
import br.dev.erick.soldout.catalog.exception.NotFoundException;
import br.dev.erick.soldout.catalog.model.EventCategory;
import br.dev.erick.soldout.catalog.service.ShowcaseService;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

@WebMvcTest(ShowcaseController.class)
@Import(SecurityConfig.class)
class ShowcaseControllerTest {

    private static final Instant STARTS_AT = Instant.parse("2027-01-09T23:00:00Z");

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private ShowcaseService showcaseService;

    @Test
    void showcaseIsOpenToEveryone() throws Exception {
        ShowcaseEventResponse card = new ShowcaseEventResponse(
                UUID.randomUUID(),
                "Noite do Rock",
                EventCategory.SHOW,
                STARTS_AT,
                "Arena Centro",
                "São Paulo",
                new BigDecimal("150.00"),
                false);
        when(showcaseService.search("rock", EventCategory.SHOW, "São Paulo", 0, 12))
                .thenReturn(new ShowcasePageResponse(List.of(card), 0, 12, 1, 1));

        mockMvc.perform(get("/events")
                        .param("q", "rock")
                        .param("category", "SHOW")
                        .param("city", "São Paulo"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.events[0].title").value("Noite do Rock"))
                .andExpect(jsonPath("$.events[0].priceFrom").value(150.0))
                .andExpect(jsonPath("$.totalEvents").value(1));
    }

    @Test
    void eventPageIsOpenToEveryone() throws Exception {
        UUID eventId = UUID.randomUUID();
        when(showcaseService.find(eventId))
                .thenReturn(new EventDetailResponse(
                        eventId,
                        "Noite do Rock",
                        "Três bandas, uma noite.",
                        EventCategory.SHOW,
                        STARTS_AT,
                        "Arena Centro",
                        "São Paulo",
                        "Av. Paulista, 1000",
                        4,
                        false,
                        List.of(new SectorDetail(UUID.randomUUID(), "Pista", 2, 5, new BigDecimal("150.00")))));

        mockMvc.perform(get("/events/{eventId}", eventId))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.sectors[0].name").value("Pista"))
                .andExpect(jsonPath("$.maxSeatsPerOrder").value(4));
    }

    @Test
    void unpublishedEventIsNotFound() throws Exception {
        UUID eventId = UUID.randomUUID();
        when(showcaseService.find(eventId)).thenThrow(new NotFoundException("Evento não encontrado."));

        mockMvc.perform(get("/events/{eventId}", eventId))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.detail").value("Evento não encontrado."));
    }

    @Test
    void unknownCategoryIsABadRequest() throws Exception {
        mockMvc.perform(get("/events").param("category", "OPERA"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.title").value("Dados inválidos"));

        verifyNoInteractions(showcaseService);
    }

    @Test
    void pagesHoldAtMostFiftyEvents() throws Exception {
        mockMvc.perform(get("/events").param("size", "51")).andExpect(status().isBadRequest());

        verifyNoInteractions(showcaseService);
    }
}
