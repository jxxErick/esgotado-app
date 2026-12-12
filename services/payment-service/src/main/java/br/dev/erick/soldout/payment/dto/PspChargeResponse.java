package br.dev.erick.soldout.payment.dto;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;

/** The part of the bank's charge this service reads. */
@JsonIgnoreProperties(ignoreUnknown = true)
public record PspChargeResponse(String chargeId, String reference, String status, String pixCopyPaste) {}
