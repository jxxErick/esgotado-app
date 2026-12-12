package br.dev.erick.soldout.payment.dto;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;

/** The part of the bank's refund this service reads. */
@JsonIgnoreProperties(ignoreUnknown = true)
public record PspRefundResponse(String refundId, String chargeId) {}
