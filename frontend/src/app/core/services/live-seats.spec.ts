import { TestBed } from '@angular/core/testing';
import { eventSources } from '../../../testing/fake-event-source';
import { EVENT_SOURCE, LiveSeats, LiveSeatsEvent } from './live-seats';

describe('LiveSeats', () => {
  function watch() {
    const sources = eventSources();
    TestBed.configureTestingModule({
      providers: [{ provide: EVENT_SOURCE, useValue: sources.open }],
    });
    const events: LiveSeatsEvent[] = [];
    const subscription = TestBed.inject(LiveSeats)
      .watch('e-1')
      .subscribe((event) => events.push(event));
    return { sources: sources.opened, events, subscription };
  }

  afterEach(() => vi.useRealTimers());

  it('opens the stream of the event and reports opening and changes', () => {
    const { sources, events } = watch();

    sources[0].open();
    sources[0].send('seats-changed', {
      eventId: 'e-1',
      seats: [{ seatId: 's-1', status: 'HELD' }],
    });

    expect(sources[0].url).toBe('/api/booking/events/e-1/seats/stream');
    expect(events).toEqual([
      { kind: 'opened' },
      { kind: 'changed', change: { eventId: 'e-1', seats: [{ seatId: 's-1', status: 'HELD' }] } },
    ]);
  });

  it('leaves a dropped stream to the browser, which reconnects by itself', () => {
    const { sources, events } = watch();

    sources[0].fail(false);

    expect(events).toEqual([{ kind: 'interrupted' }]);
    expect(sources).toHaveLength(1);
  });

  it('opens a new stream a little after the browser gives up', () => {
    vi.useFakeTimers();
    const { sources } = watch();

    sources[0].fail(true);
    vi.advanceTimersByTime(3000);

    expect(sources[0].closed).toBe(true);
    expect(sources).toHaveLength(2);
  });

  it('closes the stream when nobody watches anymore', () => {
    const { sources, subscription } = watch();

    subscription.unsubscribe();

    expect(sources[0].closed).toBe(true);
  });
});
