package br.dev.erick.soldout.catalog.repository;

import br.dev.erick.soldout.catalog.model.Venue;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface VenueRepository extends JpaRepository<Venue, UUID> {

    List<Venue> findByOrganizerIdOrderByName(UUID organizerId);
}
