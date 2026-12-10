package br.dev.erick.soldout.catalog.dto;

import java.util.List;

public record ShowcasePageResponse(
        List<ShowcaseEventResponse> events, int page, int size, long totalEvents, int totalPages) {}
