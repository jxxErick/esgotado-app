import { TestBed } from '@angular/core/testing';
import { button, textOf, type } from '../../../../testing/dom';
import { PT_BR } from '../../../../testing/locale';
import { NewVenue } from '../models/organizer';
import { VenueForm } from './venue-form';

describe('VenueForm', () => {
  async function render() {
    TestBed.configureTestingModule({ providers: PT_BR });
    const fixture = TestBed.createComponent(VenueForm);
    const sent: NewVenue[] = [];
    fixture.componentInstance.submitted.subscribe((venue) => sent.push(venue));
    await fixture.whenStable();
    const root = fixture.nativeElement as HTMLElement;
    return { fixture, root, sent };
  }

  it('adds up the seats of the sectors as they are typed', async () => {
    const { fixture, root } = await render();
    expect(textOf(root)).toContain('Total: 200 de até 5.000 lugares');

    button(root, 'Adicionar setor').click();
    await fixture.whenStable();
    type(root.querySelector('#sector-rows-1'), '10');
    type(root.querySelector('#sector-seats-1'), '30');
    await fixture.whenStable();

    expect(textOf(root)).toContain('Total: 500 de até 5.000 lugares');
  });

  it('refuses a venue past the seat limit', async () => {
    const { fixture, root, sent } = await render();
    type(root.querySelector('#venue-name'), 'Arena');
    type(root.querySelector('#venue-city'), 'Recife');
    type(root.querySelector('#venue-address'), 'Av. Central, 100');
    type(root.querySelector('#sector-rows-0'), '100');
    type(root.querySelector('#sector-seats-0'), '60');
    await fixture.whenStable();

    button(root, 'Salvar local').click();
    await fixture.whenStable();

    expect(sent).toEqual([]);
    expect(textOf(root)).toContain('O local passa de 5.000 lugares');
  });

  it('points at the missing fields instead of sending', async () => {
    const { fixture, root, sent } = await render();

    button(root, 'Salvar local').click();
    await fixture.whenStable();

    expect(sent).toEqual([]);
    expect(textOf(root.querySelector('#venue-name-error'))).toBe('Preencha este campo.');
    expect(root.querySelector('#venue-name')?.getAttribute('aria-invalid')).toBe('true');
  });

  it('sends the venue with its sectors, trimmed', async () => {
    const { fixture, root, sent } = await render();
    type(root.querySelector('#venue-name'), ' Arena Recife ');
    type(root.querySelector('#venue-city'), 'Recife');
    type(root.querySelector('#venue-address'), 'Av. Central, 100');
    type(root.querySelector('#sector-name-0'), 'Pista ');
    await fixture.whenStable();

    button(root, 'Salvar local').click();

    expect(sent).toEqual([
      {
        name: 'Arena Recife',
        city: 'Recife',
        address: 'Av. Central, 100',
        sectors: [{ name: 'Pista', rowCount: 10, seatsPerRow: 20 }],
      },
    ]);
  });
});
