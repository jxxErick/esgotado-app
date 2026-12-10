package br.dev.erick.soldout.catalog.model;

import static br.dev.erick.soldout.catalog.model.ModelFixtures.NOW;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.ORGANIZER;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.OTHER_ORGANIZER;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.camarote;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.details;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.draft;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.pista;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.prices;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.venue;
import static java.time.temporal.ChronoUnit.DAYS;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import br.dev.erick.soldout.catalog.exception.BusinessRuleException;
import br.dev.erick.soldout.catalog.exception.ConflictException;
import java.math.BigDecimal;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;

class EventTest {

    private final Venue venue = venue();

    @Test
    void startsAsADraftOfItsOrganizer() {
        Event event = draft(venue);

        assertThat(event.getStatus()).isEqualTo(EventStatus.DRAFT);
        assertThat(event.isOwnedBy(ORGANIZER)).isTrue();
        assertThat(event.isOwnedBy(OTHER_ORGANIZER)).isFalse();
        assertThat(event.getPublishedAt()).isNull();
    }

    @Test
    void cannotBeCreatedForADateThatAlreadyCame() {
        EventDetails today = new EventDetails("Show", null, EventCategory.SHOW, NOW, 4, WaitingRoom.off());

        assertThatThrownBy(() -> Event.draft(ORGANIZER, venue, today, NOW))
                .isInstanceOf(BusinessRuleException.class)
                .hasMessage("A data do evento precisa ser no futuro.");
    }

    @Test
    void publishingNeedsAPriceForEverySector() {
        Event event = draft(venue);
        event.replacePrices(Map.of(pista(venue).getId(), new BigDecimal("150.00")));

        assertThatThrownBy(() -> event.publish(NOW))
                .isInstanceOf(BusinessRuleException.class)
                .hasMessage("Defina o preço de todos os setores antes de publicar.");
        assertThat(event.isPublished()).isFalse();
    }

    @Test
    void publishingOpensTheSales() {
        Event event = draft(venue);
        event.replacePrices(prices(venue));

        event.publish(NOW);

        assertThat(event.isPublished()).isTrue();
        assertThat(event.getPublishedAt()).isEqualTo(NOW);
    }

    @Test
    void isPublishedOnlyOnce() {
        Event event = draft(venue);
        event.replacePrices(prices(venue));
        event.publish(NOW);

        assertThatThrownBy(() -> event.publish(NOW))
                .isInstanceOf(ConflictException.class)
                .hasMessage("O evento já foi publicado.");
    }

    @Test
    void cannotBePublishedAfterItsDate() {
        Event event = draft(venue);
        event.replacePrices(prices(venue));

        assertThatThrownBy(() -> event.publish(details().startsAt().plus(1, DAYS)))
                .isInstanceOf(BusinessRuleException.class)
                .hasMessage("A data do evento já passou.");
    }

    @Test
    void pricesFreezeOnceTheSalesOpen() {
        Event event = draft(venue);
        event.replacePrices(prices(venue));
        event.publish(NOW);

        assertThatThrownBy(() -> event.replacePrices(prices(venue)))
                .isInstanceOf(ConflictException.class)
                .hasMessage("Os preços não mudam depois que as vendas abrem.");
    }

    @Test
    void pricesOnlyForSectorsOfItsVenue() {
        Event event = draft(venue);

        assertThatThrownBy(() -> event.replacePrices(Map.of(UUID.randomUUID(), BigDecimal.TEN)))
                .isInstanceOf(BusinessRuleException.class)
                .hasMessage("Algum setor informado não é deste local.");
    }

    @Test
    void newPricesReplaceTheOldOnes() {
        Event event = draft(venue);
        event.replacePrices(prices(venue));

        event.replacePrices(Map.of(camarote(venue).getId(), new BigDecimal("380.00")));

        assertThat(event.priceOf(pista(venue))).isEmpty();
        assertThat(event.priceOf(camarote(venue))).contains(new BigDecimal("380.00"));
    }

    @Test
    void lowestPriceIsTheCheapestSector() {
        Event event = draft(venue);
        assertThat(event.lowestPrice()).isEmpty();

        event.replacePrices(prices(venue));

        assertThat(event.lowestPrice()).contains(new BigDecimal("150.00"));
    }
}
