package br.dev.erick.soldout.booking.controller;

import static br.dev.erick.soldout.booking.controller.Logins.customer;
import static br.dev.erick.soldout.booking.controller.Logins.organizer;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import br.dev.erick.soldout.booking.config.SecurityConfig;
import br.dev.erick.soldout.booking.dto.CreateOrderRequest;
import br.dev.erick.soldout.booking.dto.CreateOrderRequest.TicketChoice;
import br.dev.erick.soldout.booking.dto.OrderResponse;
import br.dev.erick.soldout.booking.dto.TicketResponse;
import br.dev.erick.soldout.booking.exception.BusinessRuleException;
import br.dev.erick.soldout.booking.model.Buyer;
import br.dev.erick.soldout.booking.model.OrderStatus;
import br.dev.erick.soldout.booking.model.PaymentMethod;
import br.dev.erick.soldout.booking.model.TicketStatus;
import br.dev.erick.soldout.booking.model.TicketType;
import br.dev.erick.soldout.booking.service.OrderService;
import br.dev.erick.soldout.booking.service.TicketService;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;

@WebMvcTest({OrderController.class, TicketController.class})
@Import(SecurityConfig.class)
class OrderControllerTest {

    private static final UUID CUSTOMER = UUID.randomUUID();
    private static final Buyer WITHOUT_EMAIL = new Buyer(CUSTOMER, null);
    private static final UUID HOLD_ID = UUID.randomUUID();
    private static final UUID ORDER_ID = UUID.randomUUID();
    private static final UUID EVENT_ID = UUID.randomUUID();
    private static final UUID SEAT_ID = UUID.randomUUID();
    private static final Instant NOW = Instant.parse("2026-12-12T15:00:00Z");

    private static final OrderResponse ORDER = new OrderResponse(
            ORDER_ID,
            HOLD_ID,
            EVENT_ID,
            "Banda X — Turnê 2027",
            NOW.plusSeconds(86_400),
            OrderStatus.PENDING_PAYMENT,
            PaymentMethod.PIX,
            new BigDecimal("99.00"),
            null,
            null,
            NOW.plusSeconds(600),
            NOW,
            null,
            List.of(new OrderResponse.Item(
                    SEAT_ID,
                    "Pista",
                    "A",
                    1,
                    TicketType.HALF,
                    new BigDecimal("90.00"),
                    new BigDecimal("9.00"),
                    new BigDecimal("99.00"))));

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private OrderService orderService;

    @MockitoBean
    private TicketService ticketService;

    @Test
    void placesTheOrderOfTheCustomerInTheToken() throws Exception {
        when(orderService.place(eq(WITHOUT_EMAIL), any(CreateOrderRequest.class)))
                .thenReturn(ORDER);

        mockMvc.perform(orderRequest().with(customer(CUSTOMER)))
                .andExpect(status().isCreated())
                .andExpect(header().string("Location", "/orders/" + ORDER_ID))
                .andExpect(jsonPath("$.status").value("PENDING_PAYMENT"))
                .andExpect(jsonPath("$.totalAmount").value(99.00))
                .andExpect(jsonPath("$.items[0].ticketType").value("HALF"))
                .andExpect(jsonPath("$.items[0].serviceFee").value(9.00));
        verify(orderService)
                .place(
                        WITHOUT_EMAIL,
                        new CreateOrderRequest(
                                HOLD_ID, List.of(new TicketChoice(SEAT_ID, TicketType.HALF)), PaymentMethod.PIX, null));
    }

    @Test
    void sendsTheTicketsToTheAddressTheCustomerConfirmed() throws Exception {
        Buyer buyer = new Buyer(CUSTOMER, "cliente@example.com");
        when(orderService.place(eq(buyer), any(CreateOrderRequest.class))).thenReturn(ORDER);

        mockMvc.perform(orderRequest().with(customer(CUSTOMER, "cliente@example.com", true)))
                .andExpect(status().isCreated());

        verify(orderService).place(eq(buyer), any(CreateOrderRequest.class));
    }

    /** It may be someone else's, and whoever has a ticket's QR gets in with it. */
    @Test
    void sendsNoTicketsToAnAddressNobodyConfirmed() throws Exception {
        when(orderService.place(eq(WITHOUT_EMAIL), any(CreateOrderRequest.class)))
                .thenReturn(ORDER);

        mockMvc.perform(orderRequest().with(customer(CUSTOMER, "outra.pessoa@example.com", false)))
                .andExpect(status().isCreated());

        verify(orderService).place(eq(WITHOUT_EMAIL), any(CreateOrderRequest.class));
    }

    @Test
    void passesTheCouponCodeAlong() throws Exception {
        when(orderService.place(eq(WITHOUT_EMAIL), any(CreateOrderRequest.class)))
                .thenReturn(ORDER);

        mockMvc.perform(post("/orders")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"holdId":"%s","tickets":[{"seatId":"%s","type":"HALF"}],"paymentMethod":"PIX",\
                                "couponCode":"ESGOTADO10"}
                                """.formatted(HOLD_ID, SEAT_ID))
                        .with(customer(CUSTOMER)))
                .andExpect(status().isCreated());
        verify(orderService)
                .place(
                        WITHOUT_EMAIL,
                        new CreateOrderRequest(
                                HOLD_ID,
                                List.of(new TicketChoice(SEAT_ID, TicketType.HALF)),
                                PaymentMethod.PIX,
                                "ESGOTADO10"));
    }

    @Test
    void pointsToTheMissingChoices() throws Exception {
        mockMvc.perform(post("/orders")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"tickets\":[{\"seatId\":\"%s\"}]}".formatted(SEAT_ID))
                        .with(customer(CUSTOMER)))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.fields.holdId").exists())
                .andExpect(jsonPath("$.fields.paymentMethod").exists())
                .andExpect(jsonPath("$.fields['tickets[0].type']").exists());
        verifyNoInteractions(orderService);
    }

    @Test
    void refusesAnUnknownPaymentMethod() throws Exception {
        mockMvc.perform(post("/orders")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"holdId\":\"%s\",\"tickets\":[],\"paymentMethod\":\"BOLETO\"}".formatted(HOLD_ID))
                        .with(customer(CUSTOMER)))
                .andExpect(status().isBadRequest());
        verifyNoInteractions(orderService);
    }

    @Test
    void saysWhatIsWrongWithTheChoice() throws Exception {
        when(orderService.place(any(), any()))
                .thenThrow(new BusinessRuleException("Escolha inteira ou meia para cada assento da reserva."));

        mockMvc.perform(orderRequest().with(customer(CUSTOMER)))
                .andExpect(status().isUnprocessableContent())
                .andExpect(jsonPath("$.detail").value("Escolha inteira ou meia para cada assento da reserva."));
    }

    @Test
    void onlyCustomersOrder() throws Exception {
        mockMvc.perform(orderRequest()).andExpect(status().isUnauthorized());
        mockMvc.perform(orderRequest().with(organizer())).andExpect(status().isForbidden());
        mockMvc.perform(get("/tickets").with(organizer())).andExpect(status().isForbidden());
        verifyNoInteractions(orderService, ticketService);
    }

    @Test
    void showsTheCustomersOrdersAndTickets() throws Exception {
        when(orderService.list(CUSTOMER)).thenReturn(List.of(ORDER));
        when(orderService.get(ORDER_ID, CUSTOMER)).thenReturn(ORDER);
        when(ticketService.list(CUSTOMER))
                .thenReturn(List.of(new TicketResponse(
                        UUID.randomUUID(),
                        ORDER_ID,
                        EVENT_ID,
                        "Banda X — Turnê 2027",
                        "Arena Centro",
                        "São Paulo",
                        NOW.plusSeconds(86_400),
                        "Pista",
                        "A",
                        1,
                        TicketType.HALF,
                        "eyJ0aWNrZXRJZCI6Ii4uLiJ9.c2lnbmF0dXJl",
                        TicketStatus.VALID,
                        null)));

        mockMvc.perform(get("/orders").with(customer(CUSTOMER)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].orderId").value(ORDER_ID.toString()));
        mockMvc.perform(get("/orders/{orderId}", ORDER_ID).with(customer(CUSTOMER)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.eventTitle").value("Banda X — Turnê 2027"));
        mockMvc.perform(get("/tickets").with(customer(CUSTOMER)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].code").value("eyJ0aWNrZXRJZCI6Ii4uLiJ9.c2lnbmF0dXJl"))
                .andExpect(jsonPath("$[0].ticketType").value("HALF"));
    }

    private static MockHttpServletRequestBuilder orderRequest() {
        return post("/orders").contentType(MediaType.APPLICATION_JSON).content("""
                {"holdId":"%s","tickets":[{"seatId":"%s","type":"HALF"}],"paymentMethod":"PIX"}
                """.formatted(HOLD_ID, SEAT_ID));
    }
}
