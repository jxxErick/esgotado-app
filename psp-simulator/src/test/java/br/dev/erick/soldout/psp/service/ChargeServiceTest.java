package br.dev.erick.soldout.psp.service;

import static br.dev.erick.soldout.psp.PspFixtures.API_KEY;
import static br.dev.erick.soldout.psp.PspFixtures.NOW;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.argThat;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;

import br.dev.erick.soldout.psp.PspFixtures;
import br.dev.erick.soldout.psp.dto.ChargeResponse;
import br.dev.erick.soldout.psp.dto.CreateChargeRequest;
import br.dev.erick.soldout.psp.dto.RefundResponse;
import br.dev.erick.soldout.psp.exception.BankUnavailableException;
import br.dev.erick.soldout.psp.exception.BusinessRuleException;
import br.dev.erick.soldout.psp.exception.NotFoundException;
import br.dev.erick.soldout.psp.exception.UnauthorizedException;
import br.dev.erick.soldout.psp.model.ChaosSettings;
import br.dev.erick.soldout.psp.model.ChargeMethod;
import br.dev.erick.soldout.psp.model.ChargeStatus;
import br.dev.erick.soldout.psp.model.WebhookType;
import br.dev.erick.soldout.psp.repository.ChargeRepository;
import java.math.BigDecimal;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.UUID;
import org.junit.jupiter.api.Test;

class ChargeServiceTest {

    private static final BigDecimal AMOUNT = new BigDecimal("396.00");

    private final WebhookService webhooks = mock(WebhookService.class);
    private final ChargeRepository charges = new ChargeRepository();
    private final ChargeService service = service(PspFixtures.calm());

    private ChargeService service(ChaosService chaos) {
        return new ChargeService(
                charges,
                webhooks,
                chaos,
                PspFixtures.noTraces(),
                PspFixtures.properties(),
                Clock.fixed(NOW, ZoneOffset.UTC));
    }

    private static final ChaosSettings ALWAYS_FAILING = new ChaosSettings(Duration.ZERO, 1, false, Duration.ZERO, 0);

    private static CreateChargeRequest pix(Instant expiresAt) {
        return new CreateChargeRequest("order-1", AMOUNT, ChargeMethod.PIX, expiresAt);
    }

    @Test
    void refusesAWrongApiKey() {
        assertThatThrownBy(() -> service.create("wrong-key", "key-1", pix(null)))
                .isInstanceOf(UnauthorizedException.class);
    }

    @Test
    void createsAPixChargeWithItsCopyPasteCode() {
        ChargeResponse charge = service.create(API_KEY, "key-1", pix(null));

        assertThat(charge.status()).isEqualTo(ChargeStatus.PENDING);
        assertThat(charge.reference()).isEqualTo("order-1");
        assertThat(charge.expiresAt()).isEqualTo(NOW.plus(Duration.ofMinutes(15)));
        assertThat(charge.pixCopyPaste())
                .contains(
                        "pix.esgotado.dev/qr/v2/" + charge.chargeId().toString().replace("-", ""))
                .contains("5406396.00", "ESGOTADO INGRESSOS");
        assertThat(charge.merchantName()).isEqualTo("Esgotado Ingressos");
    }

    @Test
    void keepsTheDueTimeTheMerchantAsksFor() {
        Instant orderExpiresAt = NOW.plus(Duration.ofMinutes(9));

        assertThat(service.create(API_KEY, "key-1", pix(orderExpiresAt)).expiresAt())
                .isEqualTo(orderExpiresAt);
    }

    @Test
    void aCardChargeHasNoPixCodeNorDueTime() {
        ChargeResponse charge =
                service.create(API_KEY, "key-1", new CreateChargeRequest("order-1", AMOUNT, ChargeMethod.CARD, null));

        assertThat(charge.pixCopyPaste()).isNull();
        assertThat(charge.expiresAt()).isNull();
    }

    @Test
    void theSameIdempotencyKeyGivesBackTheFirstCharge() {
        ChargeResponse first = service.create(API_KEY, "key-1", pix(null));
        ChargeResponse again = service.create(
                API_KEY, "key-1", new CreateChargeRequest("order-2", BigDecimal.TEN, ChargeMethod.CARD, null));

        assertThat(again.chargeId()).isEqualTo(first.chargeId());
        assertThat(again.reference()).isEqualTo("order-1");
        assertThat(service.create(API_KEY, "key-2", pix(null)).chargeId()).isNotEqualTo(first.chargeId());
    }

    @Test
    void refusesABlankIdempotencyKey() {
        assertThatThrownBy(() -> service.create(API_KEY, " ", pix(null))).isInstanceOf(BusinessRuleException.class);
    }

    @Test
    void payingTellsTheMerchant() {
        ChargeResponse charge = service.create(API_KEY, "key-1", pix(null));

        assertThat(service.pay(charge.chargeId()).status()).isEqualTo(ChargeStatus.PAID);

        verify(webhooks).notify(argThat(paid -> paid.getId().equals(charge.chargeId())), eq(WebhookType.PAID));
    }

    @Test
    void cancellingTwiceTellsTheMerchantOnce() {
        ChargeResponse charge = service.create(API_KEY, "key-1", pix(null));

        service.cancel(API_KEY, charge.chargeId());
        assertThat(service.cancel(API_KEY, charge.chargeId()).status()).isEqualTo(ChargeStatus.CANCELLED);

        verify(webhooks, times(1)).notify(any(), eq(WebhookType.CANCELLED));
    }

    @Test
    void cancellingNeedsTheApiKey() {
        ChargeResponse charge = service.create(API_KEY, "key-1", pix(null));

        assertThatThrownBy(() -> service.cancel("wrong-key", charge.chargeId()))
                .isInstanceOf(UnauthorizedException.class);
    }

    @Test
    void refundingTwiceWithTheSameKeyGivesBackTheSameRefund() {
        ChargeResponse charge = service.create(API_KEY, "key-1", pix(null));
        service.pay(charge.chargeId());

        RefundResponse first = service.refund(API_KEY, charge.chargeId(), "refund-1");
        RefundResponse again = service.refund(API_KEY, charge.chargeId(), "refund-1");

        assertThat(again).isEqualTo(first);
        assertThat(first.amount()).isEqualByComparingTo(AMOUNT);
        assertThat(service.get(charge.chargeId()).status()).isEqualTo(ChargeStatus.REFUNDED);
        verify(webhooks, times(1)).notify(any(), eq(WebhookType.REFUNDED));
    }

    @Test
    void answersNotFoundForAnUnknownCharge() {
        UUID unknown = UUID.randomUUID();

        assertThatThrownBy(() -> service.pay(unknown)).isInstanceOf(NotFoundException.class);
        verifyNoInteractions(webhooks);
    }

    @Test
    void anUnstableBankFailsTheMerchantCallsBeforeDoingAnything() {
        ChargeService unstable = service(PspFixtures.chaos(ALWAYS_FAILING, 0.5));

        assertThatThrownBy(() -> unstable.create(API_KEY, "key-1", pix(null)))
                .isInstanceOf(BankUnavailableException.class);
        assertThat(charges.findPending(ChargeMethod.PIX)).isEmpty();

        ChargeResponse charge = service.create(API_KEY, "key-1", pix(null));
        assertThatThrownBy(() -> unstable.cancel(API_KEY, charge.chargeId()))
                .isInstanceOf(BankUnavailableException.class);
        assertThatThrownBy(() -> unstable.refund(API_KEY, charge.chargeId(), "refund-1"))
                .isInstanceOf(BankUnavailableException.class);
        assertThat(service.get(charge.chargeId()).status()).isEqualTo(ChargeStatus.PENDING);
        verifyNoInteractions(webhooks);
    }

    @Test
    void theChaosLeavesTheBankAppAlone() {
        ChargeResponse charge = service.create(API_KEY, "key-1", pix(null));
        ChargeService unstable = service(PspFixtures.chaos(ALWAYS_FAILING, 0.5));

        assertThat(unstable.get(charge.chargeId()).status()).isEqualTo(ChargeStatus.PENDING);
        assertThat(unstable.pay(charge.chargeId()).status()).isEqualTo(ChargeStatus.PAID);
    }

    @Test
    void aWrongApiKeyIsRefusedBeforeAnyChaos() {
        ChargeService unstable = service(PspFixtures.chaos(ALWAYS_FAILING, 0.5));

        assertThatThrownBy(() -> unstable.create("wrong-key", "key-1", pix(null)))
                .isInstanceOf(UnauthorizedException.class);
    }
}
