package br.dev.erick.soldout.payment.controller;

import br.dev.erick.soldout.payment.dto.PaymentResponse;
import br.dev.erick.soldout.payment.service.PaymentService;
import java.util.UUID;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RestController;

/** The payment screen polls this until the Pix code shows up, then until the payment is approved (RF13). */
@RestController
public class PaymentController {

    private final PaymentService paymentService;

    public PaymentController(PaymentService paymentService) {
        this.paymentService = paymentService;
    }

    @GetMapping("/orders/{orderId}")
    public PaymentResponse get(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID orderId) {
        return paymentService.get(orderId, UUID.fromString(jwt.getSubject()));
    }
}
