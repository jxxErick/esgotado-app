package br.dev.erick.soldout.catalog.controller;

import br.dev.erick.soldout.catalog.dto.EventDetailResponse;
import br.dev.erick.soldout.catalog.dto.ShowcasePageResponse;
import br.dev.erick.soldout.catalog.model.EventCategory;
import br.dev.erick.soldout.catalog.service.ShowcaseService;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.Size;
import java.util.UUID;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** The public showcase: no login needed (RF05). */
@RestController
@RequestMapping("/events")
public class ShowcaseController {

    private final ShowcaseService showcaseService;

    public ShowcaseController(ShowcaseService showcaseService) {
        this.showcaseService = showcaseService;
    }

    @GetMapping
    public ShowcasePageResponse search(
            @RequestParam(required = false) @Size(max = 100) String q,
            @RequestParam(required = false) EventCategory category,
            @RequestParam(required = false) @Size(max = 80) String city,
            @RequestParam(defaultValue = "0") @Min(0) @Max(1000) int page,
            @RequestParam(defaultValue = "12") @Min(1) @Max(50) int size) {
        return showcaseService.search(q, category, city, page, size);
    }

    @GetMapping("/{eventId}")
    public EventDetailResponse find(@PathVariable UUID eventId) {
        return showcaseService.find(eventId);
    }
}
