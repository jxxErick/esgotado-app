package br.dev.erick.soldout.psp.model;

import static org.assertj.core.api.Assertions.assertThat;

import java.math.BigDecimal;
import org.junit.jupiter.api.Test;

class PixCopyPasteTest {

    @Test
    void computesTheCrcOfTheStandardCheckString() {
        assertThat(PixCopyPaste.crc16("123456789")).isEqualTo("29B1");
    }

    @Test
    void matchesTheExampleOfTheBancoCentralManual() {
        String payload = "00020126580014br.gov.bcb.pix0136123e4567-e12b-12d1-a456-426655440000"
                + "5204000053039865802BR5913Fulano de Tal6008BRASILIA62070503***6304";

        assertThat(PixCopyPaste.crc16(payload)).isEqualTo("1D3D");
    }

    @Test
    void laysOutASingleUseCodeThatEndsInItsOwnCrc() {
        String code = PixCopyPaste.of(
                        "pix.esgotado.dev/qr/v2/abc123", "Esgotado Ingressos", "São Paulo", new BigDecimal("396"))
                .value();

        assertThat(code)
                .startsWith("000201" + "010212" + "2651" + "0014br.gov.bcb.pix" + "2529pix.esgotado.dev/qr/v2/abc123")
                .contains("52040000", "5303986", "5406396.00", "5802BR", "5918ESGOTADO INGRESSOS", "6009SAO PAULO")
                .contains("62070503***6304");
        String payload = code.substring(0, code.length() - 4);
        assertThat(code).endsWith(PixCopyPaste.crc16(payload));
    }

    @Test
    void keepsNamesInPlainAsciiWithinTheirLimits() {
        String code = PixCopyPaste.of(
                        "pix.esgotado.dev/qr/v2/abc123",
                        "Associação Brasileira de Ingressos Esgotados",
                        "Florianópolis do Sul",
                        new BigDecimal("10.5"))
                .value();

        assertThat(code).contains("5924ASSOCIACAO BRASILEIRA DE", "6015FLORIANOPOLIS D", "540510.50");
    }
}
