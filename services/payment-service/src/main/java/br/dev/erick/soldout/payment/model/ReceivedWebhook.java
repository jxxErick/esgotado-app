package br.dev.erick.soldout.payment.model;

/**
 * A webhook as it arrived, before anything is trusted: the signature covers the timestamp and the body, exactly as
 * sent, and nothing else.
 */
public record ReceivedWebhook(String eventId, String timestamp, String signature, String body) {}
