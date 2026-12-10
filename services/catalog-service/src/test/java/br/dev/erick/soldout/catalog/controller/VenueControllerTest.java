package br.dev.erick.soldout.catalog.controller;

import static br.dev.erick.soldout.catalog.controller.Logins.ORGANIZER;
import static br.dev.erick.soldout.catalog.controller.Logins.customer;
import static br.dev.erick.soldout.catalog.controller.Logins.organizer;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;
import static org.springframework.http.MediaType.APPLICATION_JSON;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import br.dev.erick.soldout.catalog.config.SecurityConfig;
import br.dev.erick.soldout.catalog.dto.CreateVenueRequest;
import br.dev.erick.soldout.catalog.dto.SectorRequest;
import br.dev.erick.soldout.catalog.dto.VenueResponse;
import br.dev.erick.soldout.catalog.exception.ForbiddenException;
import br.dev.erick.soldout.catalog.service.VenueService;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.http.HttpHeaders;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

@WebMvcTest(VenueController.class)
@Import(SecurityConfig.class)
class VenueControllerTest {

    private static final String VENUE = """
            {"name": "Arena Centro", "city": "São Paulo", "address": "Av. Paulista, 1000",
             "sectors": [{"name": "Pista", "rowCount": 2, "seatsPerRow": 5},
                         {"name": "Camarote", "rowCount": 1, "seatsPerRow": 4}]}
            """;

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private VenueService venueService;

    @Test
    void registeringAVenueNeedsLogin() throws Exception {
        mockMvc.perform(post("/venues").contentType(APPLICATION_JSON).content(VENUE))
                .andExpect(status().isUnauthorized());

        verifyNoInteractions(venueService);
    }

    @Test
    void customersCannotRegisterVenues() throws Exception {
        mockMvc.perform(post("/venues")
                        .with(customer())
                        .contentType(APPLICATION_JSON)
                        .content(VENUE))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.title").value("Acesso negado"));

        verifyNoInteractions(venueService);
    }

    @Test
    void organizerRegistersAVenue() throws Exception {
        UUID venueId = UUID.randomUUID();
        when(venueService.create(eq(ORGANIZER), any()))
                .thenReturn(
                        new VenueResponse(venueId, "Arena Centro", "São Paulo", "Av. Paulista, 1000", 14, List.of()));

        mockMvc.perform(post("/venues")
                        .with(organizer())
                        .contentType(APPLICATION_JSON)
                        .content(VENUE))
                .andExpect(status().isCreated())
                .andExpect(header().string(HttpHeaders.LOCATION, "/venues/" + venueId))
                .andExpect(jsonPath("$.seatCount").value(14));

        verify(venueService)
                .create(
                        ORGANIZER,
                        new CreateVenueRequest(
                                "Arena Centro",
                                "São Paulo",
                                "Av. Paulista, 1000",
                                List.of(new SectorRequest("Pista", 2, 5), new SectorRequest("Camarote", 1, 4))));
    }

    @Test
    void invalidVenueSaysWhichFieldsAreWrong() throws Exception {
        String invalid = """
                {"name": "", "city": "São Paulo", "address": "Av. Paulista, 1000",
                 "sectors": [{"name": "Pista", "rowCount": 0, "seatsPerRow": 5}]}
                """;

        mockMvc.perform(post("/venues")
                        .with(organizer())
                        .contentType(APPLICATION_JSON)
                        .content(invalid))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.fields.name").exists())
                .andExpect(jsonPath("$.fields['sectors[0].rowCount']").exists());

        verifyNoInteractions(venueService);
    }

    @Test
    void listsTheOrganizersOwnVenues() throws Exception {
        when(venueService.listMine(ORGANIZER)).thenReturn(List.of());

        mockMvc.perform(get("/venues").with(organizer()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$").isEmpty());
    }

    @Test
    void anotherOrganizersVenueIsForbidden() throws Exception {
        UUID venueId = UUID.randomUUID();
        when(venueService.find(ORGANIZER, venueId))
                .thenThrow(new ForbiddenException("Esse local é de outro organizador."));

        mockMvc.perform(get("/venues/{venueId}", venueId).with(organizer()))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.detail").value("Esse local é de outro organizador."));
    }
}
