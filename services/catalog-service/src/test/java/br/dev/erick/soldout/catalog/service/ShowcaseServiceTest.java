package br.dev.erick.soldout.catalog.service;

import static br.dev.erick.soldout.catalog.model.ModelFixtures.CLOCK;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.NOW;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.draft;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.published;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.venue;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.assertj.core.api.Assertions.tuple;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import br.dev.erick.soldout.catalog.dto.EventDetailResponse;
import br.dev.erick.soldout.catalog.dto.EventDetailResponse.SectorDetail;
import br.dev.erick.soldout.catalog.dto.ShowcasePageResponse;
import br.dev.erick.soldout.catalog.exception.NotFoundException;
import br.dev.erick.soldout.catalog.model.Event;
import br.dev.erick.soldout.catalog.model.EventCategory;
import br.dev.erick.soldout.catalog.repository.EventRepository;
import java.math.BigDecimal;
import java.util.List;
import java.util.Optional;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.PageRequest;

@ExtendWith(MockitoExtension.class)
class ShowcaseServiceTest {

    @Mock
    private EventRepository eventRepository;

    private ShowcaseService showcaseService;

    @BeforeEach
    void setUp() {
        showcaseService = new ShowcaseService(eventRepository, CLOCK);
    }

    @Test
    void searchesTheTextLiterallyEvenWithWildcards() {
        when(eventRepository.searchShowcase(any(), any(), any(), any(), any())).thenReturn(Page.empty());

        showcaseService.search(" 50% off_now ", null, null, 0, 12);

        verify(eventRepository).searchShowcase(NOW, null, "", "%50\\% off\\_now%", PageRequest.of(0, 12));
    }

    @Test
    void blankTextMeansNoTextFilter() {
        when(eventRepository.searchShowcase(any(), any(), any(), any(), any())).thenReturn(Page.empty());

        showcaseService.search("   ", EventCategory.SHOW, "  São Paulo ", 1, 6);

        verify(eventRepository).searchShowcase(NOW, EventCategory.SHOW, "São Paulo", "", PageRequest.of(1, 6));
    }

    @Test
    void cardsShowWhereWhenAndFromHowMuch() {
        Event event = published(venue());
        when(eventRepository.searchShowcase(any(), any(), any(), any(), any()))
                .thenReturn(new PageImpl<>(List.of(event), PageRequest.of(0, 12), 1));

        ShowcasePageResponse page = showcaseService.search(null, null, null, 0, 12);

        assertThat(page.totalEvents()).isEqualTo(1);
        assertThat(page.totalPages()).isEqualTo(1);
        assertThat(page.events()).singleElement().satisfies(card -> {
            assertThat(card.title()).isEqualTo("Noite do Rock");
            assertThat(card.venueName()).isEqualTo("Arena Centro");
            assertThat(card.city()).isEqualTo("São Paulo");
            assertThat(card.priceFrom()).isEqualByComparingTo("150.00");
        });
    }

    @Test
    void detailShowsEverySectorWithItsPrice() {
        Event event = published(venue());
        when(eventRepository.findById(event.getId())).thenReturn(Optional.of(event));

        EventDetailResponse detail = showcaseService.find(event.getId());

        assertThat(detail.title()).isEqualTo("Noite do Rock");
        assertThat(detail.sectors())
                .extracting(SectorDetail::name, SectorDetail::price)
                .containsExactly(tuple("Pista", new BigDecimal("150.00")), tuple("Camarote", new BigDecimal("400.00")));
    }

    @Test
    void draftsAreNotFound() {
        Event draft = draft(venue());
        when(eventRepository.findById(draft.getId())).thenReturn(Optional.of(draft));

        assertThatThrownBy(() -> showcaseService.find(draft.getId()))
                .isInstanceOf(NotFoundException.class)
                .hasMessage("Evento não encontrado.");
    }
}
