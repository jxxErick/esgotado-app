package br.dev.erick.soldout.catalog.service;

import br.dev.erick.soldout.catalog.dto.EventDetailResponse;
import br.dev.erick.soldout.catalog.dto.ShowcaseEventResponse;
import br.dev.erick.soldout.catalog.dto.ShowcasePageResponse;
import br.dev.erick.soldout.catalog.exception.NotFoundException;
import br.dev.erick.soldout.catalog.model.Event;
import br.dev.erick.soldout.catalog.model.EventCategory;
import br.dev.erick.soldout.catalog.repository.EventRepository;
import java.time.Clock;
import java.util.UUID;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The public side: published events that are still ahead (RF05). Drafts are invisible here. */
@Service
public class ShowcaseService {

    private final EventRepository eventRepository;
    private final Clock clock;

    public ShowcaseService(EventRepository eventRepository, Clock clock) {
        this.eventRepository = eventRepository;
        this.clock = clock;
    }

    @Transactional(readOnly = true)
    public ShowcasePageResponse search(String text, EventCategory category, String city, int page, int size) {
        Page<Event> events = eventRepository.searchShowcase(
                clock.instant(), category, trimmed(city), containsPattern(text), PageRequest.of(page, size));
        return new ShowcasePageResponse(
                events.map(ShowcaseEventResponse::from).getContent(),
                page,
                size,
                events.getTotalElements(),
                events.getTotalPages());
    }

    @Transactional(readOnly = true)
    public EventDetailResponse find(UUID eventId) {
        return eventRepository
                .findById(eventId)
                .filter(Event::isPublished)
                .map(EventDetailResponse::from)
                .orElseThrow(() -> new NotFoundException("Evento não encontrado."));
    }

    private static String trimmed(String value) {
        return value == null ? "" : value.strip();
    }

    /** "rock" becomes "%rock%", with the LIKE wildcards the user typed taken literally. */
    private static String containsPattern(String text) {
        String value = trimmed(text);
        if (value.isEmpty()) {
            return "";
        }
        String escaped = value.replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_");
        return "%" + escaped + "%";
    }
}
