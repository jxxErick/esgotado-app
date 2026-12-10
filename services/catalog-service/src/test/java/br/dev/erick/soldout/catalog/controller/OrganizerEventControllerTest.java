package br.dev.erick.soldout.catalog.controller;

import static br.dev.erick.soldout.catalog.controller.Logins.ORGANIZER;
import static br.dev.erick.soldout.catalog.controller.Logins.customer;
import static br.dev.erick.soldout.catalog.controller.Logins.organizer;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;
import static org.springframework.http.MediaType.APPLICATION_JSON;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import br.dev.erick.soldout.catalog.config.SecurityConfig;
import br.dev.erick.soldout.catalog.dto.OrganizerEventResponse;
import br.dev.erick.soldout.catalog.dto.WaitingRoomSettings;
import br.dev.erick.soldout.catalog.exception.BusinessRuleException;
import br.dev.erick.soldout.catalog.model.EventCategory;
import br.dev.erick.soldout.catalog.model.EventStatus;
import br.dev.erick.soldout.catalog.service.EventService;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.http.HttpHeaders;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

@WebMvcTest(OrganizerEventController.class)
@Import(SecurityConfig.class)
class OrganizerEventControllerTest {

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private EventService eventService;

    @Test
    void ownEventsNeedTheOrganizerRole() throws Exception {
        mockMvc.perform(get("/events/mine")).andExpect(status().isUnauthorized());
        mockMvc.perform(get("/events/mine").with(customer())).andExpect(status().isForbidden());

        verifyNoInteractions(eventService);
    }

    @Test
    void organizerSeesOwnEventsDraftsIncluded() throws Exception {
        when(eventService.listMine(ORGANIZER)).thenReturn(List.of(draft()));

        mockMvc.perform(get("/events/mine").with(organizer()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].title").value("Noite do Rock"))
                .andExpect(jsonPath("$[0].status").value("DRAFT"));
    }

    @Test
    void organizerCreatesADraft() throws Exception {
        OrganizerEventResponse draft = draft();
        when(eventService.createDraft(eq(ORGANIZER), any())).thenReturn(draft);
        String request = """
                {"venueId": "%s", "title": "Noite do Rock", "category": "SHOW",
                 "startsAt": "2027-01-09T23:00:00Z", "maxSeatsPerOrder": 4,
                 "waitingRoom": {"enabled": true, "batchSize": 50, "intervalSeconds": 10}}
                """.formatted(UUID.randomUUID());

        mockMvc.perform(post("/events")
                        .with(organizer())
                        .contentType(APPLICATION_JSON)
                        .content(request))
                .andExpect(status().isCreated())
                .andExpect(header().string(HttpHeaders.LOCATION, "/events/" + draft.id()));
    }

    @Test
    void draftNeedsVenueTitleCategoryDateAndSeatLimit() throws Exception {
        mockMvc.perform(post("/events")
                        .with(organizer())
                        .contentType(APPLICATION_JSON)
                        .content("{}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.fields.venueId").exists())
                .andExpect(jsonPath("$.fields.title").exists())
                .andExpect(jsonPath("$.fields.category").exists())
                .andExpect(jsonPath("$.fields.startsAt").exists())
                .andExpect(jsonPath("$.fields.maxSeatsPerOrder").exists());

        verifyNoInteractions(eventService);
    }

    @Test
    void customersCannotCreateEvents() throws Exception {
        mockMvc.perform(post("/events")
                        .with(customer())
                        .contentType(APPLICATION_JSON)
                        .content("{}"))
                .andExpect(status().isForbidden());

        verifyNoInteractions(eventService);
    }

    @Test
    void pricesMustBePositive() throws Exception {
        String request = """
                {"prices": [{"sectorId": "%s", "price": 0}]}
                """.formatted(UUID.randomUUID());

        mockMvc.perform(put("/events/{eventId}/prices", UUID.randomUUID())
                        .with(organizer())
                        .contentType(APPLICATION_JSON)
                        .content(request))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.fields['prices[0].price']").exists());

        verifyNoInteractions(eventService);
    }

    @Test
    void publishingWithoutEveryPriceIsRefused() throws Exception {
        UUID eventId = UUID.randomUUID();
        when(eventService.publish(ORGANIZER, eventId))
                .thenThrow(new BusinessRuleException("Defina o preço de todos os setores antes de publicar."));

        mockMvc.perform(post("/events/{eventId}/publish", eventId).with(organizer()))
                .andExpect(status().is(422))
                .andExpect(jsonPath("$.type").value("urn:soldout:problem:business-rule"))
                .andExpect(jsonPath("$.detail").value("Defina o preço de todos os setores antes de publicar."));
    }

    private static OrganizerEventResponse draft() {
        return new OrganizerEventResponse(
                UUID.randomUUID(),
                "Noite do Rock",
                null,
                EventCategory.SHOW,
                Instant.parse("2027-01-09T23:00:00Z"),
                EventStatus.DRAFT,
                UUID.randomUUID(),
                "Arena Centro",
                "São Paulo",
                4,
                new WaitingRoomSettings(true, 50, 10),
                List.of(),
                null);
    }
}
