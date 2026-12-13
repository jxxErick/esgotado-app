import { TestBed } from '@angular/core/testing';
import { click } from '../../../../testing/dom';
import { PT_BR } from '../../../../testing/locale';
import { SeatPick, SectorSeats } from '../models/seat-map';
import { SeatPicker } from './seat-picker';

const SECTORS: SectorSeats[] = [
  {
    sectorId: 'sec-1',
    name: 'Pista',
    price: 180,
    availableSeats: 2,
    seats: [
      { seatId: 's-1', row: 'A', number: 1, status: 'AVAILABLE' },
      { seatId: 's-2', row: 'A', number: 2, status: 'SOLD' },
      { seatId: 's-3', row: 'B', number: 1, status: 'HELD' },
      { seatId: 's-4', row: 'B', number: 2, status: 'AVAILABLE' },
    ],
  },
];

describe('SeatPicker', () => {
  async function render(chosen: string[] = [], mine: string[] = []) {
    TestBed.configureTestingModule({ providers: PT_BR });
    const fixture = TestBed.createComponent(SeatPicker);
    fixture.componentRef.setInput('sectors', SECTORS);
    fixture.componentRef.setInput('chosen', new Set(chosen));
    fixture.componentRef.setInput('mine', new Set(mine));
    const picked: SeatPick[] = [];
    fixture.componentInstance.picked.subscribe((pick) => picked.push(pick));
    await fixture.whenStable();
    const seat = (id: string) =>
      (fixture.nativeElement as HTMLElement).querySelector<SVGGElement>(`[data-seat-id="${id}"]`);
    return { fixture, picked, seat };
  }

  it('names every seat and its state for screen readers', async () => {
    const { seat } = await render(['s-4'], ['s-1']);

    expect(seat('s-1')?.getAttribute('aria-label')?.replace(/\s/g, ' ')).toBe(
      'Pista, fileira A, assento 1, R$ 180,00, reservado por você',
    );
    expect(seat('s-2')?.getAttribute('aria-disabled')).toBe('true');
    expect(seat('s-3')?.getAttribute('aria-label')).toContain('reservado');
    expect(seat('s-4')?.getAttribute('aria-checked')).toBe('true');
  });

  it('picks free seats and ignores taken ones', async () => {
    const { picked, seat } = await render();

    click(seat('s-1'));
    click(seat('s-2'));
    click(seat('s-3'));

    expect(picked.map((pick) => pick.seatId)).toEqual(['s-1']);
    expect(picked[0]).toEqual({
      seatId: 's-1',
      sectorName: 'Pista',
      row: 'A',
      number: 1,
      price: 180,
    });
  });

  it('has one tab stop and walks the seats with the arrows', async () => {
    const { fixture, picked, seat } = await render();
    expect(seat('s-1')?.getAttribute('tabindex')).toBe('0');
    expect(seat('s-4')?.getAttribute('tabindex')).toBe('-1');

    seat('s-1')?.focus();
    seat('s-1')?.dispatchEvent(new KeyboardEvent('keydown', { key: 'ArrowDown', bubbles: true }));
    await fixture.whenStable();
    expect(document.activeElement).toBe(seat('s-3'));

    seat('s-3')?.dispatchEvent(new KeyboardEvent('keydown', { key: 'ArrowRight', bubbles: true }));
    await fixture.whenStable();
    seat('s-4')?.dispatchEvent(new KeyboardEvent('keydown', { key: ' ', bubbles: true }));

    expect(seat('s-4')?.getAttribute('tabindex')).toBe('0');
    expect(picked.map((pick) => pick.seatId)).toEqual(['s-4']);
  });
});
