package br.dev.erick.soldout.psp.model;

/** What a webhook tells the merchant; the code is the "type" field of its body. */
public enum WebhookType {
    PAID("charge.paid"),
    DECLINED("charge.declined"),
    CANCELLED("charge.cancelled"),
    EXPIRED("charge.expired"),
    REFUNDED("charge.refunded");

    private final String code;

    WebhookType(String code) {
        this.code = code;
    }

    public String code() {
        return code;
    }
}
