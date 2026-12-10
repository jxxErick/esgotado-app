package br.dev.erick.soldout.catalog.service;

import br.dev.erick.soldout.catalog.model.Seat;
import br.dev.erick.soldout.catalog.model.Sector;
import java.util.ArrayList;
import java.util.List;
import org.springframework.stereotype.Service;

/** Numbers the seats of a sector: rows A, B… Z, AA, AB… and seats 1…n in each row (RF01). */
@Service
public class SeatLayoutService {

    private static final int LETTERS = 26;

    public List<Seat> layOut(Sector sector) {
        List<Seat> seats = new ArrayList<>(sector.seatCount());
        for (int row = 0; row < sector.getRowCount(); row++) {
            String label = rowLabel(row);
            for (int number = 1; number <= sector.getSeatsPerRow(); number++) {
                seats.add(new Seat(sector, label, number));
            }
        }
        return seats;
    }

    /** 0 is A, 25 is Z, 26 is AA: the way spreadsheets name their columns. */
    public String rowLabel(int rowIndex) {
        StringBuilder label = new StringBuilder();
        for (int remaining = rowIndex + 1; remaining > 0; remaining = (remaining - 1) / LETTERS) {
            label.insert(0, (char) ('A' + (remaining - 1) % LETTERS));
        }
        return label.toString();
    }
}
