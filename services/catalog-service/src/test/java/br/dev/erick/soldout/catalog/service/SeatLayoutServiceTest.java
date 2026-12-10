package br.dev.erick.soldout.catalog.service;

import static br.dev.erick.soldout.catalog.model.ModelFixtures.NOW;
import static br.dev.erick.soldout.catalog.model.ModelFixtures.ORGANIZER;
import static org.assertj.core.api.Assertions.assertThat;

import br.dev.erick.soldout.catalog.model.Seat;
import br.dev.erick.soldout.catalog.model.Sector;
import br.dev.erick.soldout.catalog.model.Venue;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;

class SeatLayoutServiceTest {

    private final SeatLayoutService seatLayoutService = new SeatLayoutService();

    @ParameterizedTest(name = "row {0} is {1}")
    @CsvSource({"0, A", "1, B", "25, Z", "26, AA", "27, AB", "51, AZ", "52, BA", "701, ZZ", "702, AAA"})
    void namesRowsLikeSpreadsheetColumns(int rowIndex, String label) {
        assertThat(seatLayoutService.rowLabel(rowIndex)).isEqualTo(label);
    }

    @Test
    void numbersEverySeatOfEveryRow() {
        Venue venue = new Venue(ORGANIZER, "Teatro Municipal", "Recife", "Rua da Aurora, 1", NOW);
        Sector plateia = venue.addSector("Plateia", 3, 4);

        List<Seat> seats = seatLayoutService.layOut(plateia);

        assertThat(seats)
                .hasSize(12)
                .allSatisfy(seat -> assertThat(seat.getSector()).isSameAs(plateia));
        assertThat(seats)
                .extracting(seat -> seat.getRowLabel() + seat.getNumber())
                .containsExactly("A1", "A2", "A3", "A4", "B1", "B2", "B3", "B4", "C1", "C2", "C3", "C4");
    }

    @Test
    void goesPastZWithDoubleLetters() {
        Venue venue = new Venue(ORGANIZER, "Estádio", "Belo Horizonte", "Av. Antônio Abrahão Caram, 1001", NOW);
        Sector arquibancada = venue.addSector("Arquibancada", 28, 1);

        List<Seat> seats = seatLayoutService.layOut(arquibancada);

        assertThat(seats).extracting(Seat::getRowLabel).endsWith("Z", "AA", "AB");
    }
}
