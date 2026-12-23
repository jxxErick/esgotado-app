package br.dev.erick.soldout.booking.client;

import br.dev.erick.soldout.booking.config.TicketEmailProperties;
import br.dev.erick.soldout.booking.exception.EmailDeliveryException;
import br.dev.erick.soldout.booking.model.Email;
import br.dev.erick.soldout.booking.model.Email.InlineImage;
import jakarta.mail.MessagingException;
import jakarta.mail.internet.MimeMessage;
import java.nio.charset.StandardCharsets;
import org.springframework.core.NestedExceptionUtils;
import org.springframework.core.io.ByteArrayResource;
import org.springframework.mail.MailException;
import org.springframework.mail.MailSendException;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.mail.javamail.MimeMessageHelper;
import org.springframework.stereotype.Component;

/** E-mail over SMTP, with the images inside the message: mail readers block the ones from outside. */
@Component
public class SmtpEmailClient implements EmailClient {

    private final JavaMailSender mailSender;
    private final TicketEmailProperties properties;

    public SmtpEmailClient(JavaMailSender mailSender, TicketEmailProperties properties) {
        this.mailSender = mailSender;
        this.properties = properties;
    }

    @Override
    public void send(Email email) {
        try {
            mailSender.send(mimeMessage(email));
        } catch (MessagingException | MailException failure) {
            throw new EmailDeliveryException("The mail server did not take it: " + reason(failure), failure);
        }
    }

    private MimeMessage mimeMessage(Email email) throws MessagingException {
        MimeMessage message = mailSender.createMimeMessage();
        MimeMessageHelper helper = new MimeMessageHelper(message, true, StandardCharsets.UTF_8.name());
        helper.setFrom(properties.from());
        helper.setTo(email.recipient());
        helper.setSubject(email.subject());
        helper.setText(email.text(), email.html());
        for (InlineImage image : email.images()) {
            helper.addInline(image.contentId(), new ByteArrayResource(image.png()), "image/png");
        }
        message.setHeader(
                "Message-ID", "<" + email.id() + "@" + properties.siteUrl().getHost() + ">");
        return message;
    }

    /** Only the kind of error: the server's own text often repeats the customer's address. */
    private static String reason(Exception failure) {
        Throwable cause = failure;
        if (failure instanceof MailSendException refused && refused.getMessageExceptions().length > 0) {
            cause = refused.getMessageExceptions()[0];
        }
        return NestedExceptionUtils.getMostSpecificCause(cause).getClass().getSimpleName();
    }
}
