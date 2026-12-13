import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { textOf } from '../../../../testing/dom';
import { PT_BR } from '../../../../testing/locale';
import { Ticket, byEvent } from '../models/ticket';
import { TicketsPage } from './tickets-page';

function ticket(
  id: string,
  eventId: string,
  startsAt: string,
  changes: Partial<Ticket> = {},
): Ticket {
  return {
    ticketId: id,
    orderId: 'o-1',
    eventId,
    eventTitle: `Evento ${eventId}`,
    venueName: 'Arena Recife',
    city: 'Recife',
    startsAt,
    sectorName: 'Pista',
    row: 'A',
    number: 1,
    ticketType: 'FULL',
    code: `signed-code-${id}`,
    status: 'VALID',
    checkedInAt: null,
    ...changes,
  };
}

describe('byEvent', () => {
  it('groups the tickets by event, the next event first', () => {
    const groups = byEvent([
      ticket('t-1', 'late', '2027-05-01T20:00:00Z'),
      ticket('t-2', 'soon', '2027-01-01T20:00:00Z'),
      ticket('t-3', 'late', '2027-05-01T20:00:00Z'),
    ]);

    expect(groups.map((group) => group.eventId)).toEqual(['soon', 'late']);
    expect(groups[1].tickets.map((item) => item.ticketId)).toEqual(['t-1', 't-3']);
  });
});

describe('TicketsPage', () => {
  it('shows a QR for each ticket, with the seat and whether it was used', async () => {
    TestBed.configureTestingModule({
      providers: [provideRouter([]), provideHttpClient(), provideHttpClientTesting(), ...PT_BR],
    });
    const fixture = TestBed.createComponent(TicketsPage);
    TestBed.tick();
    TestBed.inject(HttpTestingController)
      .expectOne('/api/booking/tickets')
      .flush([
        ticket('t-1', 'e-1', '2027-01-01T20:00:00Z', { ticketType: 'HALF' }),
        ticket('t-2', 'e-1', '2027-01-01T20:00:00Z', {
          number: 2,
          status: 'USED',
          checkedInAt: '2027-01-01T19:30:00Z',
        }),
      ]);
    await fixture.whenStable();

    const root = fixture.nativeElement as HTMLElement;
    expect(root.querySelectorAll('app-ticket-card')).toHaveLength(2);
    expect(root.querySelectorAll('app-qr-code svg')).toHaveLength(2);
    const text = textOf(root);
    expect(text).toContain('Evento e-1');
    expect(text).toContain('Fileira A · Assento 1');
    expect(text).toContain('Meia');
    expect(text).toContain('Usado em');
  });

  it('says where the tickets come from when there are none', async () => {
    TestBed.configureTestingModule({
      providers: [provideRouter([]), provideHttpClient(), provideHttpClientTesting(), ...PT_BR],
    });
    const fixture = TestBed.createComponent(TicketsPage);
    TestBed.tick();
    TestBed.inject(HttpTestingController).expectOne('/api/booking/tickets').flush([]);
    await fixture.whenStable();

    expect(textOf(fixture.nativeElement)).toContain('Você ainda não tem ingressos');
  });
});
