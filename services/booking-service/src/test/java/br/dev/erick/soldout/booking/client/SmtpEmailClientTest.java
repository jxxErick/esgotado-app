package br.dev.erick.soldout.booking.client;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import br.dev.erick.soldout.booking.config.TicketEmailProperties;
import br.dev.erick.soldout.booking.exception.EmailDeliveryException;
import br.dev.erick.soldout.booking.model.Email;
import br.dev.erick.soldout.booking.model.Email.InlineImage;
import com.icegreen.greenmail.util.GreenMail;
import com.icegreen.greenmail.util.ServerSetup;
import jakarta.mail.BodyPart;
import jakarta.mail.Message.RecipientType;
import jakarta.mail.MessagingException;
import jakarta.mail.Multipart;
import jakarta.mail.Part;
import jakarta.mail.internet.MimeMessage;
import java.net.InetAddress;
import java.net.ServerSocket;
import java.util.ArrayList;
import java.util.List;
import java.util.function.Consumer;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;
import org.springframework.boot.autoconfigure.AutoConfigurations;
import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.boot.mail.autoconfigure.MailSenderAutoConfiguration;
import org.springframework.boot.test.context.ConfigDataApplicationContextInitializer;
import org.springframework.boot.test.context.runner.ApplicationContextRunner;
import org.springframework.context.annotation.Import;

/** Over a real SMTP conversation, with the mail settings of the service's own application.yml. */
class SmtpEmailClientTest {

    private static final byte[] PNG = {(byte) 0x89, 'P', 'N', 'G', 1, 2, 3};
    private static final Email EMAIL = email("cliente@example.com", "Seus ingressos: Banda X — Turnê 2027");

    private final GreenMail server = new GreenMail(new ServerSetup(0, "127.0.0.1", ServerSetup.PROTOCOL_SMTP));

    @BeforeEach
    void start() {
        server.start();
    }

    @AfterEach
    void stop() {
        server.stop();
    }

    @Test
    void deliversBothVersionsAndTheImagesTheHtmlShows() throws Exception {
        withClient(serverPort(), client -> client.send(EMAIL));

        MimeMessage received = onlyMessage();
        assertThat(received.getFrom())
                .extracting(Object::toString)
                .containsExactly("Esgotado <ingressos@esgotado.test>");
        assertThat(received.getRecipients(RecipientType.TO))
                .extracting(Object::toString)
                .containsExactly("cliente@example.com");
        assertThat(received.getSubject()).isEqualTo("Seus ingressos: Banda X — Turnê 2027");
        List<Part> parts = partsOf(received);
        assertThat(parts)
                .extracting(SmtpEmailClientTest::mediaType)
                .containsExactly("text/plain", "text/html", "image/png");
        assertThat(parts.get(0).getContent()).isEqualTo("Fileira A · Assento 1");
        assertThat(parts.get(1).getContent()).isEqualTo("<img src=\"cid:ticket-0\">");
        assertThat(parts.get(2).getHeader("Content-ID")).containsExactly("<ticket-0>");
        assertThat(parts.get(2).getInputStream().readAllBytes()).isEqualTo(PNG);
    }

    /** A crash after the server took it sends it again: the mailbox can tell it is the same e-mail. */
    @Test
    void theSameEmailKeepsItsMessageId() throws Exception {
        withClient(serverPort(), client -> {
            client.send(EMAIL);
            client.send(EMAIL);
        });

        assertThat(server.getReceivedMessages())
                .hasSize(2)
                .allSatisfy(message -> assertThat(message.getMessageID()).isEqualTo("<order-1@localhost>"));
    }

    @Test
    void aLineBreakInTheTitleAddsNoHeader() throws Exception {
        withClient(
                serverPort(),
                client -> client.send(email("cliente@example.com", "Show\r\nBcc: outra.pessoa@example.com")));

        assertThat(onlyMessage().getHeader("Bcc")).isNull();
        assertThat(onlyMessage().getAllRecipients()).hasSize(1);
    }

    @Test
    void aServerThatIsDownIsAFailureToTryAgain() {
        int port = serverPort();
        server.stop();

        withClient(
                port,
                client -> assertThatThrownBy(() -> client.send(EMAIL))
                        .isInstanceOf(EmailDeliveryException.class)
                        .hasMessage("The mail server did not take it: ConnectException"));
    }

    @Test
    @Timeout(20)
    void aServerThatNeverAnswersIsAFailureToo() throws Exception {
        try (ServerSocket silent = new ServerSocket(0, 5, InetAddress.getByName("127.0.0.1"))) {
            withClient(
                    silent.getLocalPort(),
                    client -> assertThatThrownBy(() -> client.send(EMAIL))
                            .isInstanceOf(EmailDeliveryException.class)
                            .hasMessage("The mail server did not take it: SocketTimeoutException"));
        }
    }

    /** GreenMail offers TLS with a certificate nobody signed, as an impostor would. */
    @Test
    void withTlsOnAServerNobodyVouchesForGetsNothing() {
        withClient(
                serverPort(),
                client -> assertThatThrownBy(() -> client.send(EMAIL)).isInstanceOf(EmailDeliveryException.class),
                "MAIL_TLS=true");

        assertThat(server.getReceivedMessages()).isEmpty();
    }

    @Test
    void theReasonNeverShowsTheAddress() {
        withClient(
                serverPort(),
                client -> assertThatThrownBy(
                                () -> client.send(email("endereço inválido @example.com", "Seus ingressos")))
                        .isInstanceOf(EmailDeliveryException.class)
                        .hasMessage("The mail server did not take it: AddressException"));
    }

    private static Email email(String recipient, String subject) {
        return new Email(
                "order-1",
                recipient,
                subject,
                "Fileira A · Assento 1",
                "<img src=\"cid:ticket-0\">",
                List.of(new InlineImage("ticket-0", PNG)));
    }

    private int serverPort() {
        return server.getSmtp().getPort();
    }

    private static void withClient(int port, Consumer<EmailClient> use, String... settings) {
        new ApplicationContextRunner()
                .withInitializer(new ConfigDataApplicationContextInitializer())
                .withConfiguration(AutoConfigurations.of(MailSenderAutoConfiguration.class))
                .withUserConfiguration(MailSettings.class)
                .withPropertyValues("spring.mail.host=127.0.0.1", "spring.mail.port=" + port)
                .withPropertyValues(settings)
                .run(context -> use.accept(context.getBean(EmailClient.class)));
    }

    private MimeMessage onlyMessage() {
        assertThat(server.getReceivedMessages()).hasSize(1);
        return server.getReceivedMessages()[0];
    }

    /** The leaves of the message, in order. */
    private static List<Part> partsOf(Part part) throws Exception {
        if (!(part.getContent() instanceof Multipart multipart)) {
            return List.of(part);
        }
        List<Part> leaves = new ArrayList<>();
        for (int index = 0; index < multipart.getCount(); index++) {
            BodyPart child = multipart.getBodyPart(index);
            leaves.addAll(partsOf(child));
        }
        return leaves;
    }

    private static String mediaType(Part part) {
        try {
            return part.getContentType().split(";")[0].toLowerCase();
        } catch (MessagingException unreadable) {
            throw new AssertionError(unreadable);
        }
    }

    @EnableConfigurationProperties(TicketEmailProperties.class)
    @Import(SmtpEmailClient.class)
    static class MailSettings {}
}
