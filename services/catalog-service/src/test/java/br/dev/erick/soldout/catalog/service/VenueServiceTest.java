package br.dev.erick.soldout.catalog.service;

import static br.dev.erick.soldout.catalog.model.ModelFixtures.CLOCK;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.ORGANIZER;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.OTHER_ORGANIZER;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.venue;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import br.dev.erick.soldout.catalog.config.CatalogProperties;
import br.dev.erick.soldout.catalog.dto.CreateVenueRequest;
import br.dev.erick.soldout.catalog.dto.SectorRequest;
import br.dev.erick.soldout.catalog.dto.SectorResponse;
import br.dev.erick.soldout.catalog.dto.VenueResponse;
import br.dev.erick.soldout.catalog.exception.BusinessRuleException;
import br.dev.erick.soldout.catalog.exception.ForbiddenException;
import br.dev.erick.soldout.catalog.exception.NotFoundException;
import br.dev.erick.soldout.catalog.model.Seat;
import br.dev.erick.soldout.catalog.model.Venue;
import br.dev.erick.soldout.catalog.repository.SeatRepository;
import br.dev.erick.soldout.catalog.repository.VenueRepository;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Captor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

@ExtendWith(MockitoExtension.class)
class VenueServiceTest {

    @Mock
    private VenueRepository venueRepository;

    @Mock
    private SeatRepository seatRepository;

    @Captor
    private ArgumentCaptor<List<Seat>> savedSeats;

    private VenueService venueService;

    @BeforeEach
    void setUp() {
        venueService = new VenueService(
                venueRepository, seatRepository, new SeatLayoutService(), new CatalogProperties(5000), CLOCK);
    }

    @Test
    void registersTheVenueWithEverySeatOfEverySector() {
        when(venueRepository.save(any(Venue.class))).thenAnswer(call -> call.getArgument(0));

        VenueResponse venue = venueService.create(
                ORGANIZER, request(new SectorRequest(" Pista ", 2, 5), new SectorRequest("Camarote", 1, 4)));

        assertThat(venue.name()).isEqualTo("Arena Centro");
        assertThat(venue.seatCount()).isEqualTo(14);
        assertThat(venue.sectors()).extracting(SectorResponse::name).containsExactly("Pista", "Camarote");
        verify(seatRepository, times(2)).saveAll(savedSeats.capture());
        assertThat(savedSeats.getAllValues()).extracting(List::size).containsExactly(10, 4);
    }

    @Test
    void refusesVenuesAboveFiveThousandSeats() {
        CreateVenueRequest tooBig = request(new SectorRequest("Pista", 50, 100), new SectorRequest("Camarote", 1, 1));

        assertThatThrownBy(() -> venueService.create(ORGANIZER, tooBig))
                .isInstanceOf(BusinessRuleException.class)
                .hasMessage("Um local pode ter no máximo 5.000 assentos; este teria 5.001.");
        verifyNoInteractions(venueRepository, seatRepository);
    }

    @Test
    void refusesTwoSectorsWithTheSameName() {
        CreateVenueRequest repeated = request(new SectorRequest("Pista", 1, 1), new SectorRequest(" pista ", 1, 1));

        assertThatThrownBy(() -> venueService.create(ORGANIZER, repeated))
                .isInstanceOf(BusinessRuleException.class)
                .hasMessage("Dois setores não podem ter o mesmo nome: pista.");
        verifyNoInteractions(venueRepository, seatRepository);
    }

    @Test
    void showsAVenueOnlyToItsOrganizer() {
        Venue venue = venue();
        when(venueRepository.findById(venue.getId())).thenReturn(Optional.of(venue));

        assertThat(venueService.find(ORGANIZER, venue.getId()).name()).isEqualTo("Arena Centro");
        assertThatThrownBy(() -> venueService.find(OTHER_ORGANIZER, venue.getId()))
                .isInstanceOf(ForbiddenException.class)
                .hasMessage("Esse local é de outro organizador.");
    }

    @Test
    void unknownVenueIsNotFound() {
        UUID unknown = UUID.randomUUID();
        when(venueRepository.findById(unknown)).thenReturn(Optional.empty());

        assertThatThrownBy(() -> venueService.find(ORGANIZER, unknown))
                .isInstanceOf(NotFoundException.class)
                .hasMessage("Local não encontrado.");
    }

    private static CreateVenueRequest request(SectorRequest... sectors) {
        return new CreateVenueRequest(" Arena Centro ", "São Paulo", "Av. Paulista, 1000", List.of(sectors));
    }
}
