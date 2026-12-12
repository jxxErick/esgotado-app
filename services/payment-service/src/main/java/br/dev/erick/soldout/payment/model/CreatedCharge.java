package br.dev.erick.soldout.payment.model;

/** The charge the bank created; only Pix has a copy-paste code. */
public record CreatedCharge(String chargeId, String pixCopyPaste) {}
