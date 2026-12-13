import { TestBed } from '@angular/core/testing';
import { button, textOf, type } from '../../../../testing/dom';
import { NewEvent, Venue } from '../models/organizer';
import { EventForm } from './event-form';

const VENUE: Venue = {
  id: 'v-1',
  name: 'Arena Recife',
  city: 'Recife',
  address: 'Av. Central, 100',
  seatCount: 200,
  sectors: [{ id: 'sec-1', name: 'Pista', rowCount: 10, seatsPerRow: 20, seatCount: 200 }],
};

describe('EventForm', () => {
  async function render() {
    const fixture = TestBed.createComponent(EventForm);
    fixture.componentRef.setInput('venues', [VENUE]);
    const sent: NewEvent[] = [];
    fixture.componentInstance.submitted.subscribe((event) => sent.push(event));
    await fixture.whenStable();
    return { fixture, root: fixture.nativeElement as HTMLElement, sent };
  }

  function localInput(date: Date): string {
    const pad = (value: number) => String(value).padStart(2, '0');
    return `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}T${pad(date.getHours())}:${pad(date.getMinutes())}`;
  }

  it('asks for a date in the future', async () => {
    const { fixture, root, sent } = await render();
    type(root.querySelector('#event-starts-at'), '2020-01-01T20:00');

    button(root, 'Criar rascunho').click();
    await fixture.whenStable();

    expect(sent).toEqual([]);
    expect(textOf(root.querySelector('#event-starts-at-error'))).toBe(
      'Escolha uma data no futuro.',
    );
  });

  it('sends the draft with the date as an instant and the waiting room settings', async () => {
    const { fixture, root, sent } = await render();
    const startsAt = new Date(Date.now() + 30 * 24 * 3600_000);
    startsAt.setSeconds(0, 0);
    type(root.querySelector('#event-venue'), 'v-1');
    type(root.querySelector('#event-title'), ' Noite do Rock ');
    type(root.querySelector('#event-starts-at'), localInput(startsAt));
    const room = root.querySelector<HTMLInputElement>('input[type="checkbox"]');
    room?.click();
    await fixture.whenStable();
    type(root.querySelector('#event-batch'), '100');

    button(root, 'Criar rascunho').click();

    expect(sent).toEqual([
      {
        venueId: 'v-1',
        title: 'Noite do Rock',
        description: null,
        category: 'SHOW',
        startsAt: startsAt.toISOString(),
        maxSeatsPerOrder: 4,
        waitingRoom: { enabled: true, batchSize: 100, intervalSeconds: 10 },
      },
    ]);
  });
});
