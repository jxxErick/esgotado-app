package br.dev.erick.soldout.booking.service;

import static br.dev.erick.soldout.booking.model.ModelFixtures.CUSTOMER;
import static br.dev.erick.soldout.booking.model.ModelFixtures.activeHold;
import static br.dev.erick.soldout.booking.model.ModelFixtures.pendingOrder;
import static br.dev.erick.soldout.booking.model.ModelFixtures.sale;
import static br.dev.erick.soldout.booking.model.ModelFixtures.ticket;
import static org.assertj.core.api.Assertions.assertThat;

import br.dev.erick.soldout.booking.config.EmailTemplateConfig;
import br.dev.erick.soldout.booking.config.TicketEmailProperties;
import br.dev.erick.soldout.booking.model.CustomerOrder;
import br.dev.erick.soldout.booking.model.Email;
import br.dev.erick.soldout.booking.model.Email.InlineImage;
import br.dev.erick.soldout.booking.model.EventSale;
import br.dev.erick.soldout.booking.model.Ticket;
import java.net.URI;
import java.time.ZoneId;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.context.annotation.AnnotationConfigApplicationContext;
import org.springframework.test.util.ReflectionTestUtils;
import org.thymeleaf.ITemplateEngine;

class TicketEmailWriterTest {

    private final TicketEmailWriter writer = new TicketEmailWriter(
            new AnnotationConfigApplicationContext(EmailTemplateConfig.class).getBean(ITemplateEngine.class),
            new QrCodeRenderer(),
            new TicketEmailProperties(
                    "ingressos@esgotado.example",
                    URI.create("https://esgotado.example"),
                    ZoneId.of("America/Sao_Paulo")));

    private final CustomerOrder order = pendingOrder(activeHold(CUSTOMER));
    private final EventSale sale = sale();
    private final List<Ticket> tickets = List.of(
            ticket(UUID.randomUUID(), order, 0, "code-of-a1"), ticket(UUID.randomUUID(), order, 1, "code-of-a2"));

    @Test
    void goesToTheOrdersAddressWithTheSameIdEveryTime() {
        Email email = writer.write(order, sale, tickets);

        assertThat(email.recipient()).isEqualTo("cliente@example.com");
        assertThat(email.subject()).isEqualTo("Seus ingressos: Banda X — Turnê 2027");
        assertThat(email.id()).isEqualTo(order.getId().toString());
        assertThat(writer.write(order, sale, tickets).id()).isEqualTo(email.id());
    }

    @Test
    void tellsTheShowAndEverySeatInPlainText() {
        assertThat(writer.write(order, sale, tickets).text())
                .isEqualToNormalizingNewlines("""
                Banda X — Turnê 2027
                sábado, 20 de março de 2027 às 12:00
                Arena Centro, São Paulo

                Pagamento aprovado. Estes são os seus ingressos:

                - Pista, fileira A, assento 1 (inteira)
                - Pista, fileira A, assento 2 (meia: leve o documento)

                O QR para a entrada está na versão com imagens desta mensagem e em Meus ingressos:
                https://esgotado.example/ingressos

                Cada QR vale uma entrada, para quem mostrar primeiro. Não encaminhe esta mensagem.

                Pedido %s
                """.formatted(order.getId()));
    }

    @Test
    void showsEachSeatNextToItsQr() throws Exception {
        Email email = writer.write(order, sale, tickets);

        assertThat(email.html())
                .contains("Banda X — Turnê 2027", "sábado, 20 de março de 2027 às 12:00", "Arena Centro, São Paulo")
                .containsSubsequence(
                        "Fileira A · Assento 1",
                        "Inteira",
                        "src=\"cid:ticket-0\"",
                        "Fileira A · Assento 2",
                        "Meia: leve o documento",
                        "src=\"cid:ticket-1\"")
                .contains("alt=\"QR do ingresso: Pista, fileira A, assento 2\"")
                .contains("href=\"https://esgotado.example/ingressos\"")
                .doesNotContain(" th:");
        assertThat(email.images()).extracting(InlineImage::contentId).containsExactly("ticket-0", "ticket-1");
        assertThat(QrImages.read(email.images().get(0).png())).isEqualTo("code-of-a1");
        assertThat(QrImages.read(email.images().get(1).png())).isEqualTo("code-of-a2");
    }

    @Test
    void aSingleTicketReadsInTheSingular() {
        Email email = writer.write(order, sale, tickets.subList(0, 1));

        assertThat(email.subject()).isEqualTo("Seu ingresso: Banda X — Turnê 2027");
        assertThat(email.text()).contains("Este é o seu ingresso:");
        assertThat(email.images()).hasSize(1);
    }

    /** The title is the organizer's text: it must never become markup in a customer's mailbox. */
    @Test
    void theTitleIsTextInBothVersions() {
        ReflectionTestUtils.setField(sale, "title", "<b>Rock</b> & \"Amigos\"");

        Email email = writer.write(order, sale, tickets);

        assertThat(email.html()).contains("&lt;b&gt;Rock&lt;/b&gt; &amp; ").doesNotContain("<b>");
        assertThat(email.text()).startsWith("<b>Rock</b> & \"Amigos\"");
    }
}
