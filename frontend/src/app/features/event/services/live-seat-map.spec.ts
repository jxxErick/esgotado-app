import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';
import { eventSources } from '../../../../testing/fake-event-source';
import { EVENT_SOURCE } from '../../../core/services/live-seats';
import { SeatMap } from '../models/seat-map';
import { LiveSeatMap, applyChanges } from './live-seat-map';

const MAP: SeatMap = {
  eventId: 'e-1',
  title: 'Noite do Rock',
  venueName: 'Arena Recife',
  city: 'Recife',
  startsAt: '2027-03-20T23:00:00Z',
  maxSeatsPerOrder: 4,
  sectors: [
    {
      sectorId: 'sec-1',
      name: 'Pista',
      price: 180,
      availableSeats: 2,
      seats: [
        { seatId: 's-1', row: 'A', number: 1, status: 'AVAILABLE' },
        { seatId: 's-2', row: 'A', number: 2, status: 'AVAILABLE' },
      ],
    },
  ],
};

describe('applyChanges', () => {
  it('changes the seats and recounts the free ones of their sector', () => {
    const changed = applyChanges(MAP, [{ seatId: 's-2', status: 'SOLD' }]);

    expect(changed.sectors[0].seats[1].status).toBe('SOLD');
    expect(changed.sectors[0].availableSeats).toBe(1);
    expect(MAP.sectors[0].seats[1].status).toBe('AVAILABLE');
  });

  it('keeps the same map when nothing changes', () => {
    expect(applyChanges(MAP, [{ seatId: 's-1', status: 'AVAILABLE' }])).toBe(MAP);
  });
});

describe('LiveSeatMap', () => {
  function setUp() {
    const sources = eventSources();
    TestBed.configureTestingModule({
      providers: [
        LiveSeatMap,
        { provide: EVENT_SOURCE, useValue: sources.open },
        provideHttpClient(),
        provideHttpClientTesting(),
      ],
    });
    const live = TestBed.inject(LiveSeatMap);
    live.watch('e-1');
    return { live, sources: sources.opened, backend: TestBed.inject(HttpTestingController) };
  }

  it('loads the map once the stream is open, with what changed meanwhile on top', () => {
    const { live, sources, backend } = setUp();

    sources[0].open();
    sources[0].send('seats-changed', {
      eventId: 'e-1',
      seats: [{ seatId: 's-1', status: 'HELD' }],
    });
    backend.expectOne('/api/booking/events/e-1/seats').flush(MAP);

    expect(live.connection()).toBe('live');
    expect(live.map()?.sectors[0].seats[0].status).toBe('HELD');
  });

  it('applies live changes to the loaded map', () => {
    const { live, sources, backend } = setUp();
    sources[0].open();
    backend.expectOne('/api/booking/events/e-1/seats').flush(MAP);

    sources[0].send('seats-changed', {
      eventId: 'e-1',
      seats: [{ seatId: 's-2', status: 'SOLD' }],
    });

    expect(live.map()?.sectors[0].seats[1].status).toBe('SOLD');
  });

  it('loads the map again after a reconnection, since the changes in between are lost', () => {
    const { live, sources, backend } = setUp();
    sources[0].open();
    backend.expectOne('/api/booking/events/e-1/seats').flush(MAP);

    sources[0].fail(false);
    expect(live.connection()).toBe('reconnecting');
    sources[0].open();

    backend
      .expectOne('/api/booking/events/e-1/seats')
      .flush(applyChanges(MAP, [{ seatId: 's-1', status: 'SOLD' }]));
    expect(live.map()?.sectors[0].seats[0].status).toBe('SOLD');
  });
});
