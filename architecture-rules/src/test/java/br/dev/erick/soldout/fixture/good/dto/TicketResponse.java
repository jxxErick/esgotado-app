package br.dev.erick.soldout.fixture.good.dto;

import java.math.BigDecimal;

public record TicketResponse(Long id, BigDecimal price, String paymentStatus) {}
