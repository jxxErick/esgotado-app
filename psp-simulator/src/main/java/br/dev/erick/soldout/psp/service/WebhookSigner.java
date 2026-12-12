package br.dev.erick.soldout.psp.service;

import static java.nio.charset.StandardCharsets.UTF_8;

import br.dev.erick.soldout.psp.config.PspProperties;
import java.security.GeneralSecurityException;
import java.util.HexFormat;
import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import org.springframework.stereotype.Component;

/**
 * X-Psp-Signature: sha256=hex(HMAC-SHA256(secret, timestamp + "." + body)). The timestamp inside the signature is
 * what lets the merchant refuse an old webhook played again (docs/02-design.md §9).
 */
@Component
public class WebhookSigner {

    private static final String ALGORITHM = "HmacSHA256";

    private final SecretKeySpec key;

    public WebhookSigner(PspProperties properties) {
        this.key = new SecretKeySpec(properties.webhookSecret().getBytes(UTF_8), ALGORITHM);
    }

    public String sign(long timestamp, String body) {
        try {
            Mac mac = Mac.getInstance(ALGORITHM);
            mac.init(key);
            return "sha256=" + HexFormat.of().formatHex(mac.doFinal((timestamp + "." + body).getBytes(UTF_8)));
        } catch (GeneralSecurityException unavailable) {
            throw new IllegalStateException("HmacSHA256 is not available in this JVM", unavailable);
        }
    }
}
