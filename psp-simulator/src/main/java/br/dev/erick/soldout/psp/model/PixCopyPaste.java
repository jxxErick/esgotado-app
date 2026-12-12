package br.dev.erick.soldout.psp.model;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.nio.charset.StandardCharsets;
import java.text.Normalizer;
import java.util.Locale;

/**
 * The Pix "copia e cola" of a single-use charge: a BR Code (EMV merchant-presented mode) as the Banco Central manual
 * lays it out. Each field is id + two-digit length + content, and the last one is a CRC16 over everything before it.
 */
public record PixCopyPaste(String value) {

    private static final String PIX_GUI = "br.gov.bcb.pix";
    private static final int NAME_LIMIT = 25;
    private static final int CITY_LIMIT = 15;

    public static PixCopyPaste of(String location, String merchantName, String merchantCity, BigDecimal amount) {
        String payload = field("00", "01")
                + field("01", "12")
                + field("26", field("00", PIX_GUI) + field("25", location))
                + field("52", "0000")
                + field("53", "986")
                + field("54", amount.setScale(2, RoundingMode.HALF_UP).toPlainString())
                + field("58", "BR")
                + field("59", plain(merchantName, NAME_LIMIT))
                + field("60", plain(merchantCity, CITY_LIMIT))
                // A dynamic code keeps its txid behind the location, so the reference field is "***"
                + field("62", field("05", "***"))
                + "6304";
        return new PixCopyPaste(payload + crc16(payload));
    }

    /** CRC16-CCITT-FALSE (polynomial 0x1021, starting at 0xFFFF) as four uppercase hex digits. */
    static String crc16(String payload) {
        int crc = 0xFFFF;
        for (byte octet : payload.getBytes(StandardCharsets.UTF_8)) {
            crc ^= (octet & 0xFF) << 8;
            for (int bit = 0; bit < 8; bit++) {
                crc = (crc & 0x8000) != 0 ? (crc << 1) ^ 0x1021 : crc << 1;
                crc &= 0xFFFF;
            }
        }
        return "%04X".formatted(crc);
    }

    private static String field(String id, String content) {
        return id + "%02d".formatted(content.length()) + content;
    }

    /** Readers expect plain uppercase ASCII: no accents, cut to the field's limit. */
    private static String plain(String text, int limit) {
        String ascii = Normalizer.normalize(text, Normalizer.Form.NFD).replaceAll("[^\\x20-\\x7E]", "");
        String upper = ascii.toUpperCase(Locale.ROOT);
        return (upper.length() > limit ? upper.substring(0, limit) : upper).strip();
    }
}
