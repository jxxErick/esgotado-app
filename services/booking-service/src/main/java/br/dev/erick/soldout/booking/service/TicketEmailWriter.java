package br.dev.erick.soldout.booking.service;

import br.dev.erick.soldout.booking.config.TicketEmailProperties;
import br.dev.erick.soldout.booking.model.CustomerOrder;
import br.dev.erick.soldout.booking.model.Email;
import br.dev.erick.soldout.booking.model.Email.InlineImage;
import br.dev.erick.soldout.booking.model.EventSale;
import br.dev.erick.soldout.booking.model.Ticket;
import java.time.format.DateTimeFormatter;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.stream.IntStream;
import org.springframework.stereotype.Component;
import org.thymeleaf.ITemplateEngine;
import org.thymeleaf.context.Context;

/** Writes the e-mail with the tickets of a paid order: the show, each seat and its QR, which the gate reads (RF31). */
@Component
public class TicketEmailWriter {

    private static final Locale PORTUGUESE = Locale.of("pt", "BR");
    private static final DateTimeFormatter SHOW_TIME =
            DateTimeFormatter.ofPattern("EEEE, d 'de' MMMM 'de' yyyy 'às' HH:mm", PORTUGUESE);

    private final ITemplateEngine templates;
    private final QrCodeRenderer qrCodes;
    private final TicketEmailProperties properties;

    public TicketEmailWriter(ITemplateEngine templates, QrCodeRenderer qrCodes, TicketEmailProperties properties) {
        this.templates = templates;
        this.qrCodes = qrCodes;
        this.properties = properties;
    }

    public Email write(CustomerOrder order, EventSale sale, List<Ticket> tickets) {
        String subject = (tickets.size() == 1 ? "Seu ingresso: " : "Seus ingressos: ") + sale.getTitle();
        Context context = new Context(
                PORTUGUESE,
                Map.of(
                        "subject", subject,
                        "title", sale.getTitle(),
                        "showTime", SHOW_TIME.format(sale.getStartsAt().atZone(properties.zone())),
                        "place", sale.getVenueName() + ", " + sale.getCity(),
                        "tickets", tickets,
                        "ticketsUrl", properties.siteUrl().resolve("/ingressos"),
                        "orderId", order.getId()));
        return new Email(
                order.getId().toString(),
                order.getTicketEmail(),
                subject,
                templates.process("tickets.txt", context),
                templates.process("tickets.html", context),
                qrCodesOf(tickets));
    }

    /** The template shows them by the ticket's place in the list: ticket-0, ticket-1 and so on. */
    private List<InlineImage> qrCodesOf(List<Ticket> tickets) {
        return IntStream.range(0, tickets.size())
                .mapToObj(index -> new InlineImage(
                        "ticket-" + index, qrCodes.png(tickets.get(index).getCode())))
                .toList();
    }
}
