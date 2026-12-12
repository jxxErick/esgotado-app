package br.dev.erick.soldout.psp.model;

import java.util.UUID;

/** One delivery attempt: the body and the headers that let the merchant trust it (docs/02-design.md §9). */
public record SignedWebhook(UUID eventId, long timestamp, String signature, String body) {}
