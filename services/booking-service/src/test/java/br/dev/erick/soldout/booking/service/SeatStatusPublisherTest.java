package br.dev.erick.soldout.booking.service;

import static br.dev.erick.soldout.booking.model.ModelFixtures.A1;
import static br.dev.erick.soldout.booking.model.ModelFixtures.A2;
import static br.dev.erick.soldout.booking.model.ModelFixtures.EVENT_ID;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;

import br.dev.erick.soldout.booking.client.SeatStatusClient;
import br.dev.erick.soldout.booking.dto.SeatsChangedMessage;
import br.dev.erick.soldout.booking.model.SeatStatus;
import java.util.List;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.transaction.support.TransactionSynchronizationUtils;

class SeatStatusPublisherTest {

    private final SeatStatusClient client = mock(SeatStatusClient.class);
    private final SeatStatusPublisher publisher = new SeatStatusPublisher(client);

    @BeforeEach
    void startTransaction() {
        TransactionSynchronizationManager.initSynchronization();
    }

    @AfterEach
    void endTransaction() {
        TransactionSynchronizationManager.clearSynchronization();
    }

    @Test
    void announcesTheChangeOnlyOnceTheTransactionCommits() {
        publisher.publishAfterCommit(EVENT_ID, List.of(A1, A2), SeatStatus.HELD);
        verifyNoInteractions(client);

        TransactionSynchronizationUtils.triggerAfterCommit();

        verify(client).broadcast(SeatsChangedMessage.of(EVENT_ID, List.of(A1, A2), SeatStatus.HELD));
    }

    @Test
    void announcesNothingWhenTheTransactionRollsBack() {
        publisher.publishAfterCommit(EVENT_ID, List.of(A1), SeatStatus.HELD);

        TransactionSynchronizationUtils.triggerAfterCompletion(TransactionSynchronization.STATUS_ROLLED_BACK);

        verifyNoInteractions(client);
    }

    @Test
    void announcesNothingWhenNoSeatChanged() {
        publisher.publishAfterCommit(EVENT_ID, List.of(), SeatStatus.AVAILABLE);

        TransactionSynchronizationUtils.triggerAfterCommit();

        verifyNoInteractions(client);
    }
}
