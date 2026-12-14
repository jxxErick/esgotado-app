import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { Component } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { Router, provideRouter, withComponentInputBinding } from '@angular/router';
import { RouterTestingHarness } from '@angular/router/testing';
import { button, click, textOf } from '../../../../testing/dom';
import { FakeEventSource, eventSources } from '../../../../testing/fake-event-source';
import { FakeUser, fakeKeycloak } from '../../../../testing/fake-keycloak';
import { PT_BR } from '../../../../testing/locale';
import { AuthService } from '../../../core/auth/auth.service';
import { KEYCLOAK, KeycloakClient } from '../../../core/auth/keycloak';
import { EVENT_SOURCE } from '../../../core/services/live-seats';
import { EventDetail } from '../models/event-detail';
import { SeatMap } from '../models/seat-map';
import { QueuePass } from '../models/waiting-room';
import { EventPage } from './event-page';

@Component({ selector: 'app-checkout-stub', template: 'pagamento' })
class CheckoutStub {}

const DETAIL: EventDetail = {
  id: 'e-1',
  title: 'Noite do Rock',
  description: 'Três bandas, uma noite.',
  category: 'SHOW',
  startsAt: '2027-03-20T23:00:00Z',
  venueName: 'Arena Recife',
  city: 'Recife',
  address: 'Av. Central, 100',
  maxSeatsPerOrder: 2,
  waitingRoomEnabled: false,
  sectors: [{ id: 'sec-1', name: 'Pista', rowCount: 2, seatsPerRow: 2, price: 180 }],
};

const WITH_LINE: EventDetail = { ...DETAIL, waitingRoomEnabled: true };

function passFor(minutes: number): QueuePass {
  return {
    pass: 'pass-from-the-line',
    expiresAt: new Date(Date.now() + minutes * 60_000).toISOString(),
  };
}

const MAP: SeatMap = {
  eventId: 'e-1',
  title: 'Noite do Rock',
  venueName: 'Arena Recife',
  city: 'Recife',
  startsAt: '2027-03-20T23:00:00Z',
  maxSeatsPerOrder: 2,
  sectors: [
    {
      sectorId: 'sec-1',
      name: 'Pista',
      price: 180,
      availableSeats: 3,
      seats: [
        { seatId: 's-1', row: 'A', number: 1, status: 'AVAILABLE' },
        { seatId: 's-2', row: 'A', number: 2, status: 'AVAILABLE' },
        { seatId: 's-3', row: 'B', number: 1, status: 'AVAILABLE' },
        { seatId: 's-4', row: 'B', number: 2, status: 'SOLD' },
      ],
    },
  ],
};

describe('EventPage', () => {
  let backend: HttpTestingController;
  let keycloak: KeycloakClient;
  let streams: FakeEventSource[];

  async function open(
    user?: FakeUser,
    detail: EventDetail = DETAIL,
    pass?: QueuePass,
  ): Promise<RouterTestingHarness> {
    sessionStorage.clear();
    if (pass) {
      sessionStorage.setItem('soldout.queue-pass.e-1', JSON.stringify(pass));
    }
    const sources = eventSources();
    streams = sources.opened;
    keycloak = fakeKeycloak(user);
    TestBed.configureTestingModule({
      providers: [
        provideRouter(
          [
            { path: 'eventos/:id', component: EventPage },
            { path: 'checkout/:holdId', component: CheckoutStub },
          ],
          withComponentInputBinding(),
        ),
        provideHttpClient(),
        provideHttpClientTesting(),
        { provide: KEYCLOAK, useValue: keycloak },
        { provide: EVENT_SOURCE, useValue: sources.open },
        ...PT_BR,
      ],
    });
    await TestBed.inject(AuthService).start();
    backend = TestBed.inject(HttpTestingController);
    const harness = await RouterTestingHarness.create('/eventos/e-1');
    backend.expectOne('/api/catalog/events/e-1').flush(detail);
    streams[0].open();
    backend.expectOne('/api/booking/events/e-1/seats').flush(MAP);
    await harness.fixture.whenStable();
    return harness;
  }

  async function pick(harness: RouterTestingHarness, seatId: string): Promise<void> {
    click(harness.routeNativeElement?.querySelector(`[data-seat-id="${seatId}"]`));
    await harness.fixture.whenStable();
  }

  it('shows the event and its live map', async () => {
    const harness = await open();

    const text = textOf(harness.routeNativeElement);
    expect(text).toContain('Noite do Rock');
    expect(text).toContain('Ao vivo');
    expect(harness.routeNativeElement?.querySelectorAll('[role="checkbox"]')).toHaveLength(4);
  });

  it('holds the chosen seats and goes to the payment', async () => {
    const harness = await open({ roles: ['customer'] });
    await pick(harness, 's-1');
    await pick(harness, 's-2');

    button(harness.routeNativeElement, 'Reservar 2 assentos').click();
    const request = backend.expectOne('/api/booking/holds');
    expect(request.request.body).toEqual({ eventId: 'e-1', seatIds: ['s-1', 's-2'] });
    expect(request.request.headers.get('Idempotency-Key')).toMatch(/^[0-9a-f-]{36}$/);
    expect(request.request.headers.has('X-Queue-Pass')).toBe(false);
    request.flush({
      holdId: 'h-1',
      eventId: 'e-1',
      status: 'ACTIVE',
      expiresAt: '2027-03-20T20:00:00Z',
      seats: [{ seatId: 's-1' }, { seatId: 's-2' }],
    });
    await harness.fixture.whenStable();

    expect(TestBed.inject(Router).url).toBe('/checkout/h-1');
    expect(sessionStorage.getItem('soldout.hold.e-1')).toBe('h-1');
  });

  it('keeps to the seats-per-order limit of the event', async () => {
    const harness = await open({ roles: ['customer'] });
    await pick(harness, 's-1');
    await pick(harness, 's-2');
    await pick(harness, 's-3');

    expect(textOf(harness.routeNativeElement)).toContain('até 2 assentos por pedido');
    expect(textOf(harness.routeNativeElement)).toContain('Reservar 2 assentos');
  });

  it('drops a chosen seat that someone else just took', async () => {
    const harness = await open({ roles: ['customer'] });
    await pick(harness, 's-1');

    streams[0].send('seats-changed', {
      eventId: 'e-1',
      seats: [{ seatId: 's-1', status: 'HELD' }],
    });
    await harness.fixture.whenStable();

    const text = textOf(harness.routeNativeElement);
    expect(text).toContain('Alguém acabou de reservar Pista, fileira A, assento 1');
    expect(text).not.toContain('Reservar 1 assento');
  });

  it('sends a visitor to the login, keeping the chosen seats for the way back', async () => {
    const harness = await open();
    await pick(harness, 's-1');

    button(harness.routeNativeElement, 'Reservar 1 assento').click();
    await harness.fixture.whenStable();

    expect(keycloak.login).toHaveBeenCalledWith(
      expect.objectContaining({ redirectUri: `${location.origin}/eventos/e-1` }),
    );
    expect(JSON.parse(sessionStorage.getItem('soldout.picks.e-1') ?? '[]')).toHaveLength(1);
    backend.expectNone('/api/booking/holds');
  });

  it('offers to go on with the hold the customer already has', async () => {
    const harness = await open({ roles: ['customer'] });
    await pick(harness, 's-1');

    button(harness.routeNativeElement, 'Reservar 1 assento').click();
    backend.expectOne('/api/booking/holds').flush(
      {
        type: 'urn:soldout:problem:active-hold',
        title: 'Reserva em andamento',
        status: 409,
        detail: 'Você já está segurando assentos neste evento.',
        holdId: 'h-9',
      },
      { status: 409, statusText: 'Conflict' },
    );
    await harness.fixture.whenStable();

    const link =
      harness.routeNativeElement?.querySelector<HTMLAnchorElement>('a[href="/checkout/h-9"]');
    expect(textOf(link)).toBe('Continuar a reserva');
  });

  it('sends the customer to the line of an event with a waiting room', async () => {
    const harness = await open({ roles: ['customer'] }, WITH_LINE);

    const link = harness.routeNativeElement?.querySelector('a[href="/eventos/e-1/fila"]');
    expect(textOf(link)).toBe('Entrar na fila');
    await pick(harness, 's-1');

    const text = textOf(harness.routeNativeElement);
    expect(text).toContain('entre na fila para escolher os assentos');
    expect(text).not.toContain('Reservar');
  });

  it('holds with the pass of the line while it lasts', async () => {
    const harness = await open({ roles: ['customer'] }, WITH_LINE, passFor(10));
    expect(textOf(harness.routeNativeElement)).toContain('Sua vez chegou!');
    await pick(harness, 's-1');

    button(harness.routeNativeElement, 'Reservar 1 assento').click();

    const request = backend.expectOne('/api/booking/holds');
    expect(request.request.headers.get('X-Queue-Pass')).toBe('pass-from-the-line');
  });

  it('goes back to the line when the pass is refused', async () => {
    const harness = await open({ roles: ['customer'] }, WITH_LINE, passFor(10));
    await pick(harness, 's-1');

    button(harness.routeNativeElement, 'Reservar 1 assento').click();
    backend.expectOne('/api/booking/holds').flush(
      {
        type: 'urn:soldout:problem:queue-pass',
        title: 'Fila virtual',
        status: 403,
        detail: 'Seu passe da fila venceu. Entre na sala de espera de novo.',
      },
      { status: 403, statusText: 'Forbidden' },
    );
    await harness.fixture.whenStable();

    expect(textOf(harness.routeNativeElement)).toContain('Seu passe da fila venceu');
    expect(harness.routeNativeElement?.querySelector('a[href="/eventos/e-1/fila"]')).toBeTruthy();
    expect(sessionStorage.getItem('soldout.queue-pass.e-1')).toBeNull();
  });
});
