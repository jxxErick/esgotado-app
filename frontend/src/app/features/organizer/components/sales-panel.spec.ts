import { TestBed } from '@angular/core/testing';
import { textOf } from '../../../../testing/dom';
import { PT_BR } from '../../../../testing/locale';
import { SalesReport } from '../models/sales-report';
import { SalesPanel } from './sales-panel';

const REPORT: SalesReport = {
  eventId: 'e-1',
  title: 'Noite do Rock',
  startsAt: '2027-03-20T23:00:00Z',
  seats: { total: 300, available: 100, held: 0, sold: 200 },
  confirmedOrders: 90,
  ticketsSold: 200,
  halfPriceTickets: 40,
  ticketRevenue: 32400,
  serviceFees: 3240,
  sectors: [
    {
      sectorId: 'sec-1',
      name: 'Pista',
      price: 180,
      seats: { total: 200, available: 50, held: 0, sold: 150 },
      ticketsSold: 150,
      halfPriceTickets: 30,
      ticketRevenue: 24300,
      serviceFees: 2430,
    },
    {
      sectorId: 'sec-2',
      name: 'Camarote',
      price: 180,
      seats: { total: 100, available: 50, held: 0, sold: 50 },
      ticketsSold: 50,
      halfPriceTickets: 10,
      ticketRevenue: 8100,
      serviceFees: 810,
    },
  ],
};

describe('SalesPanel', () => {
  async function render() {
    TestBed.configureTestingModule({ providers: PT_BR });
    const fixture = TestBed.createComponent(SalesPanel);
    fixture.componentRef.setInput('report', REPORT);
    await fixture.whenStable();
    return fixture.nativeElement as HTMLElement;
  }

  it('leads with the headline numbers', async () => {
    const text = textOf((await render()).querySelector('.kpis'));

    expect(text).toContain('Ingressos vendidos 200 de 300 lugares');
    expect(text).toMatch(/Receita de ingressos R\$ 32\.400,00/);
    expect(text).toMatch(/Taxas de serviço R\$ 3\.240,00/);
    expect(text).toContain('Pedidos pagos 90 40 meias-entradas');
  });

  it('splits the venue by seat status, with no block for a status at zero', async () => {
    const root = await render();

    const blocks = [...root.querySelectorAll<HTMLElement>('.bar .block')];
    expect(blocks.map((block) => block.className)).toEqual([
      expect.stringContaining('block--sold'),
      expect.stringContaining('block--available'),
    ]);
    expect(blocks.map((block) => block.style.flexGrow)).toEqual(['200', '100']);
    expect(textOf(blocks[0].querySelector('.visually-hidden'))).toBe('Vendidos: 200 lugares, 67%');
    expect(blocks.every((block) => block.tabIndex === 0)).toBe(true);
  });

  it('gives every sector its row in the table, with the totals', async () => {
    const root = await render();

    const rows = [...root.querySelectorAll('tbody tr')].map((row) => textOf(row));
    expect(rows[0]).toMatch(/^Pista R\$ 180,00 150 0 50 30 R\$ 24\.300,00 R\$ 2\.430,00$/);
    expect(rows[1]).toContain('Camarote');
    expect(textOf(root.querySelector('tfoot'))).toMatch(
      /^Total 200 0 100 40 R\$ 32\.400,00 R\$ 3\.240,00$/,
    );
  });
});
