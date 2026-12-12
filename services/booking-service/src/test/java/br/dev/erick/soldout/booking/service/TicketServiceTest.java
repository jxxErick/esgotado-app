package br.dev.erick.soldout.booking.service;

import static br.dev.erick.soldout.booking.model.ModelFixtures.A1;
import static br.dev.erick.soldout.booking.model.ModelFixtures.A2;
import static br.dev.erick.soldout.booking.model.ModelFixtures.CUSTOMER;
import static br.dev.erick.soldout.booking.model.ModelFixtures.EVENT_ID;
import static br.dev.erick.soldout.booking.model.ModelFixtures.NOW;
import static br.dev.erick.soldout.booking.model.ModelFixtures.activeHold;
import static br.dev.erick.soldout.booking.model.ModelFixtures.pendingOrder;
import static br.dev.erick.soldout.booking.model.ModelFixtures.sale;
import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.anyList;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import br.dev.erick.soldout.booking.dto.TicketResponse;
import br.dev.erick.soldout.booking.model.CustomerOrder;
import br.dev.erick.soldout.booking.model.Ticket;
import br.dev.erick.soldout.booking.model.TicketClaims;
import br.dev.erick.soldout.booking.model.TicketStatus;
import br.dev.erick.soldout.booking.model.TicketType;
import br.dev.erick.soldout.booking.repository.EventSaleRepository;
import br.dev.erick.soldout.booking.repository.TicketRepository;
import java.security.KeyPairGenerator;
import java.util.List;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.json.JsonMapper;

class TicketServiceTest {

    private final TicketRepository tickets = mock(TicketRepository.class);
    private final EventSaleRepository sales = mock(EventSaleRepository.class);
    private final Ed25519TicketCodec codec;
    private final TicketService service;

    TicketServiceTest() throws Exception {
        codec = new Ed25519TicketCodec(
                KeyPairGenerator.getInstance("Ed25519").generateKeyPair(),
                JsonMapper.builder().build());
        service = new TicketService(tickets, sales, codec);
        when(tickets.saveAll(anyList())).thenAnswer(call -> call.getArgument(0));
    }

    @Test
    void issuesOneTicketPerSeatWithACodeTheGateCanCheck() {
        CustomerOrder order = pendingOrder(activeHold(CUSTOMER));

        List<Ticket> issued = service.issue(order, NOW);

        assertThat(issued).extracting(Ticket::getSeatId).containsExactly(A1, A2);
        assertThat(issued).extracting(Ticket::getTicketType).containsExactly(TicketType.FULL, TicketType.HALF);
        assertThat(issued).allSatisfy(ticket -> {
            assertThat(ticket.getStatus()).isEqualTo(TicketStatus.VALID);
            assertThat(ticket.getCustomerId()).isEqualTo(CUSTOMER);
            assertThat(ticket.getOrderId()).isEqualTo(order.getId());
            assertThat(codec.verify(ticket.getCode())).contains(new TicketClaims(ticket.getId(), EVENT_ID));
        });
        assertThat(issued.get(0).getId()).isNotEqualTo(issued.get(1).getId());
    }

    @Test
    void listsTheTicketsWithTheirEvent() {
        Ticket ticket = service.issue(pendingOrder(activeHold(CUSTOMER)), NOW).getFirst();
        when(tickets.findByCustomerIdOrderByIssuedAtDescRowLabelAscNumberAsc(CUSTOMER))
                .thenReturn(List.of(ticket));
        when(sales.findAllById(List.of(EVENT_ID))).thenReturn(List.of(sale()));

        List<TicketResponse> mine = service.list(CUSTOMER);

        assertThat(mine).singleElement().satisfies(view -> {
            assertThat(view.eventTitle()).isEqualTo("Banda X — Turnê 2027");
            assertThat(view.row()).isEqualTo("A");
            assertThat(view.code()).isEqualTo(ticket.getCode());
        });
    }
}
