import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';
import { provideRouter, withComponentInputBinding } from '@angular/router';
import { RouterTestingHarness } from '@angular/router/testing';
import { button, textOf, type } from '../../../../testing/dom';
import { FakeEventSource, eventSources } from '../../../../testing/fake-event-source';
import { PT_BR } from '../../../../testing/locale';
import { EVENT_SOURCE } from '../../../core/services/live-seats';
import { Coupon } from '../models/coupon';
import { OrganizerEvent } from '../models/organizer';
import { SalesReport } from '../models/sales-report';
import { OrganizerEventPage } from './organizer-event-page';

const DRAFT: OrganizerEvent = {
  id: 'e-1',
  title: 'Noite do Rock',
  description: null,
  category: 'SHOW',
  startsAt: '2027-03-20T23:00:00Z',
  status: 'DRAFT',
  venueId: 'v-1',
  venueName: 'Arena Recife',
  city: 'Recife',
  maxSeatsPerOrder: 4,
  waitingRoom: { enabled: false, batchSize: 50, intervalSeconds: 10 },
  prices: [
    { sectorId: 'sec-1', sectorName: 'Pista', seatCount: 200, price: null },
    { sectorId: 'sec-2', sectorName: 'Camarote', seatCount: 100, price: null },
  ],
  publishedAt: null,
};

const PRICED: OrganizerEvent = {
  ...DRAFT,
  prices: [
    { sectorId: 'sec-1', sectorName: 'Pista', seatCount: 200, price: 180 },
    { sectorId: 'sec-2', sectorName: 'Camarote', seatCount: 100, price: 350 },
  ],
};

const REPORT: SalesReport = {
  eventId: 'e-1',
  title: 'Noite do Rock',
  startsAt: '2027-03-20T23:00:00Z',
  seats: { total: 300, available: 300, held: 0, sold: 0 },
  confirmedOrders: 0,
  ticketsSold: 0,
  halfPriceTickets: 0,
  ticketRevenue: 0,
  serviceFees: 0,
  sectors: [],
};

const COUPONS_URL = '/api/booking/events/e-1/coupons';

const COUPON: Coupon = {
  code: 'ESGOTADO10',
  percentOff: 10,
  maxUses: 50,
  used: 0,
  createdAt: '2026-12-19T15:00:00Z',
};

describe('OrganizerEventPage', () => {
  let backend: HttpTestingController;
  let streams: FakeEventSource[];

  async function open(event: OrganizerEvent): Promise<RouterTestingHarness> {
    const sources = eventSources();
    streams = sources.opened;
    TestBed.configureTestingModule({
      providers: [
        provideRouter(
          [{ path: 'organizador/eventos/:id', component: OrganizerEventPage }],
          withComponentInputBinding(),
        ),
        provideHttpClient(),
        provideHttpClientTesting(),
        { provide: EVENT_SOURCE, useValue: sources.open },
        ...PT_BR,
      ],
    });
    backend = TestBed.inject(HttpTestingController);
    const harness = await RouterTestingHarness.create('/organizador/eventos/e-1');
    backend.expectOne('/api/catalog/events/mine').flush([event]);
    if (event.status === 'DRAFT') {
      await harness.fixture.whenStable();
    }
    return harness;
  }

  it('saves the prices of a draft, then publishes it after a confirmation', async () => {
    const harness = await open(DRAFT);
    const root = harness.routeNativeElement;
    expect(button(root, 'Publicar evento').disabled).toBe(true);

    type(root?.querySelector('#price-sec-1'), '180');
    type(root?.querySelector('#price-sec-2'), '350');
    button(root, 'Salvar preços').click();
    const prices = backend.expectOne('/api/catalog/events/e-1/prices');
    expect(prices.request.method).toBe('PUT');
    expect(prices.request.body).toEqual({
      prices: [
        { sectorId: 'sec-1', price: 180 },
        { sectorId: 'sec-2', price: 350 },
      ],
    });
    prices.flush(PRICED);
    await harness.fixture.whenStable();
    expect(textOf(root)).toContain('Preços salvos.');

    button(root, 'Publicar evento').click();
    await harness.fixture.whenStable();
    expect(textOf(root)).toContain('os preços não mudam mais');
    button(root?.querySelector('[role="alert"]'), 'Publicar').click();
    backend
      .expectOne('/api/catalog/events/e-1/publish')
      .flush({ ...PRICED, status: 'PUBLISHED', publishedAt: '2026-12-13T12:00:00Z' });

    const sales = await vi.waitFor(() => backend.expectOne('/api/booking/events/e-1/sales'));
    sales.flush(REPORT);
    (await vi.waitFor(() => backend.expectOne(COUPONS_URL))).flush([]);
    await harness.fixture.whenStable();
    expect(textOf(root)).toContain('Evento publicado!');
    expect(textOf(root)).toContain('Ingressos vendidos 0 de 300 lugares');
  });

  it('asks the panel again when a seat changes', async () => {
    const harness = await open({
      ...PRICED,
      status: 'PUBLISHED',
      publishedAt: '2026-12-13T12:00:00Z',
    });
    (await vi.waitFor(() => backend.expectOne('/api/booking/events/e-1/sales'))).flush(REPORT);
    (await vi.waitFor(() => backend.expectOne(COUPONS_URL))).flush([COUPON]);
    await harness.fixture.whenStable();

    streams[0].open();
    streams[0].send('seats-changed', {
      eventId: 'e-1',
      seats: [{ seatId: 's-1', status: 'SOLD' }],
    });

    const again = await vi.waitFor(() => backend.expectOne('/api/booking/events/e-1/sales'));
    again.flush({
      ...REPORT,
      seats: { total: 300, available: 299, held: 0, sold: 1 },
      ticketsSold: 1,
    });
    // The sale took a use of the coupon
    (await vi.waitFor(() => backend.expectOne(COUPONS_URL))).flush([{ ...COUPON, used: 1 }]);
    await harness.fixture.whenStable();
    const text = textOf(harness.routeNativeElement);
    expect(text).toContain('Ingressos vendidos 1 de 300 lugares');
    expect(text).toContain('ESGOTADO10 10% 1 de 50');
  });

  it('waits for the sale to open right after publishing', async () => {
    const harness = await open({
      ...PRICED,
      status: 'PUBLISHED',
      publishedAt: '2026-12-13T12:00:00Z',
    });

    (await vi.waitFor(() => backend.expectOne('/api/booking/events/e-1/sales'))).flush(
      { title: 'Não encontrado', status: 404, detail: 'Não há vendas abertas para esse evento.' },
      { status: 404, statusText: 'Not Found' },
    );
    await harness.fixture.whenStable();

    expect(textOf(harness.routeNativeElement)).toContain('Abrindo as vendas');
  });
});
