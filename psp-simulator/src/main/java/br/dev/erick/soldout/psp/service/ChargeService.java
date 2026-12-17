package br.dev.erick.soldout.psp.service;

import static java.nio.charset.StandardCharsets.UTF_8;

import br.dev.erick.soldout.psp.config.PspProperties;
import br.dev.erick.soldout.psp.dto.ChargeResponse;
import br.dev.erick.soldout.psp.dto.CreateChargeRequest;
import br.dev.erick.soldout.psp.dto.RefundResponse;
import br.dev.erick.soldout.psp.exception.BusinessRuleException;
import br.dev.erick.soldout.psp.exception.NotFoundException;
import br.dev.erick.soldout.psp.exception.UnauthorizedException;
import br.dev.erick.soldout.psp.model.Charge;
import br.dev.erick.soldout.psp.model.PixCopyPaste;
import br.dev.erick.soldout.psp.model.WebhookType;
import br.dev.erick.soldout.psp.repository.ChargeRepository;
import java.security.MessageDigest;
import java.time.Clock;
import java.time.Instant;
import java.util.UUID;
import org.springframework.stereotype.Service;

/**
 * The bank's side of a charge (docs/02-design.md §8): the merchant creates, cancels and refunds it with the API key;
 * anyone with the id sees it and pays it in the "bank's app". Only the merchant's calls suffer the chaos mode.
 */
@Service
public class ChargeService {

    private static final int IDEMPOTENCY_KEY_LIMIT = 100;

    private final ChargeRepository charges;
    private final WebhookService webhooks;
    private final ChaosService chaos;
    private final TraceHandoff traces;
    private final PspProperties properties;
    private final Clock clock;

    public ChargeService(
            ChargeRepository charges,
            WebhookService webhooks,
            ChaosService chaos,
            TraceHandoff traces,
            PspProperties properties,
            Clock clock) {
        this.charges = charges;
        this.webhooks = webhooks;
        this.chaos = chaos;
        this.traces = traces;
        this.properties = properties;
        this.clock = clock;
    }

    /** The same Idempotency-Key gives back the charge it created the first time. */
    public ChargeResponse create(String apiKey, String idempotencyKey, CreateChargeRequest request) {
        requireMerchant(apiKey);
        requireIdempotencyKey(idempotencyKey);
        chaos.disturbMerchantCall();
        return view(charges.saveOnce(idempotencyKey, () -> newCharge(request)));
    }

    public ChargeResponse get(UUID chargeId) {
        return view(find(chargeId));
    }

    /** "Pagar no app do banco": only an open Pix charge can be paid this way (RF13). */
    public ChargeResponse pay(UUID chargeId) {
        Charge charge = find(chargeId);
        charge.pay(clock.instant());
        webhooks.notify(charge, WebhookType.PAID);
        return view(charge);
    }

    /** Cancelling a closed charge changes nothing; a paid one answers charge-already-paid. */
    public ChargeResponse cancel(String apiKey, UUID chargeId) {
        requireMerchant(apiKey);
        chaos.disturbMerchantCall();
        Charge charge = find(chargeId);
        if (charge.cancel(clock.instant())) {
            webhooks.notify(charge, WebhookType.CANCELLED);
        }
        return view(charge);
    }

    /** The same Idempotency-Key gives back the same refund instead of a second one. */
    public RefundResponse refund(String apiKey, UUID chargeId, String idempotencyKey) {
        requireMerchant(apiKey);
        requireIdempotencyKey(idempotencyKey);
        chaos.disturbMerchantCall();
        Charge charge = find(chargeId);
        if (charge.refund(idempotencyKey, UUID.randomUUID(), clock.instant())) {
            webhooks.notify(charge, WebhookType.REFUNDED);
        }
        return RefundResponse.of(charge);
    }

    private Charge newCharge(CreateChargeRequest request) {
        UUID chargeId = UUID.randomUUID();
        Instant now = clock.instant();
        Charge charge = switch (request.method()) {
            case PIX -> {
                Instant expiresAt =
                        request.expiresAt() != null ? request.expiresAt() : now.plus(properties.pixExpiration());
                yield Charge.pix(
                        chargeId, request.reference(), request.amount(), pixCode(chargeId, request), now, expiresAt);
            }
            case CARD -> Charge.card(chargeId, request.reference(), request.amount(), now);
        };
        charge.keepTrace(traces.current());
        return charge;
    }

    private PixCopyPaste pixCode(UUID chargeId, CreateChargeRequest request) {
        String location = properties.pixLocation() + "/" + chargeId.toString().replace("-", "");
        return PixCopyPaste.of(location, properties.merchantName(), properties.merchantCity(), request.amount());
    }

    private Charge find(UUID chargeId) {
        return charges.findById(chargeId).orElseThrow(() -> new NotFoundException("Cobrança não encontrada."));
    }

    /** Compared in constant time, so the answer time says nothing about how much of the key was right. */
    private void requireMerchant(String apiKey) {
        if (!MessageDigest.isEqual(apiKey.getBytes(UTF_8), properties.apiKey().getBytes(UTF_8))) {
            throw new UnauthorizedException("Chave de API inválida.");
        }
    }

    private static void requireIdempotencyKey(String idempotencyKey) {
        if (idempotencyKey.isBlank() || idempotencyKey.length() > IDEMPOTENCY_KEY_LIMIT) {
            throw new BusinessRuleException("Envie um Idempotency-Key de até 100 caracteres.");
        }
    }

    private ChargeResponse view(Charge charge) {
        return ChargeResponse.of(charge, properties.merchantName());
    }
}
