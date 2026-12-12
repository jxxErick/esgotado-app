package br.dev.erick.soldout.psp.dto;

import br.dev.erick.soldout.psp.model.ChargeMethod;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.Instant;

/**
 * A charge the merchant asks for. The reference is the merchant's own id (the order) and comes back in every webhook;
 * expiresAt only matters for Pix.
 */
public record CreateChargeRequest(
        @NotBlank @Size(max = 100) String reference,

        @NotNull @DecimalMin("0.01") @Digits(integer = 8, fraction = 2)
        BigDecimal amount,

        @NotNull ChargeMethod method,
        Instant expiresAt) {}
