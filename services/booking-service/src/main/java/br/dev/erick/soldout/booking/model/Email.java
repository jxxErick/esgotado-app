package br.dev.erick.soldout.booking.model;

import java.util.List;

/**
 * An e-mail ready to send.
 *
 * @param id the same on every attempt to send it, so a mailbox that gets it twice can tell
 * @param text for whoever reads without HTML
 * @param images what the HTML shows as {@code cid:<contentId>}
 */
public record Email(String id, String recipient, String subject, String text, String html, List<InlineImage> images) {

    public record InlineImage(String contentId, byte[] png) {}
}
