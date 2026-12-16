import { CurrencyPipe, DecimalPipe } from '@angular/common';
import {
  ChangeDetectionStrategy,
  Component,
  DEFAULT_CURRENCY_CODE,
  LOCALE_ID,
  computed,
  inject,
  input,
} from '@angular/core';
import { PluralPipe } from '../../../core/pipes/plural.pipe';
import { SalesReport, SeatTotals } from '../models/sales-report';

type PartKey = 'sold' | 'held' | 'available';

interface Part {
  readonly key: PartKey;
  readonly label: string;
  readonly value: number;
  readonly share: string;
}

/** From R$ 10 mil on, a tile shows the short form ("R$ 2,5 mi") so it fits; the table keeps the exact value. */
const SHORT_MONEY_FROM = 10_000;

const PART_LABELS: Readonly<Record<PartKey, string>> = {
  sold: 'Vendidos',
  held: 'Reservados',
  available: 'Livres',
};

/**
 * The organizer's sales panel (RF27): a row of headline numbers, the venue split into sold, held and free seats, and
 * the same per sector in a table that is also the chart's readable twin. One blue ramp, darker for less done, checked
 * against the card surface with the dataviz validator (ordinal ramp, all checks pass).
 */
@Component({
  selector: 'app-sales-panel',
  imports: [CurrencyPipe, DecimalPipe, PluralPipe],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    @let data = report();
    <section class="kpis" aria-label="Resumo das vendas">
      <div class="card tile">
        <p class="label">Ingressos vendidos</p>
        <p class="value">{{ data.ticketsSold | number }}</p>
        <p class="note">de {{ data.seats.total | number }} lugares</p>
      </div>
      <div class="card tile">
        <p class="label">Receita de ingressos</p>
        <p class="value">{{ revenue() }}</p>
        <p class="note">sem as taxas de serviço</p>
      </div>
      <div class="card tile">
        <p class="label">Taxas de serviço</p>
        <p class="value">{{ fees() }}</p>
        <p class="note">pagas por quem compra</p>
      </div>
      <div class="card tile">
        <p class="label">Pedidos pagos</p>
        <p class="value">{{ data.confirmedOrders | number }}</p>
        <p class="note">{{ data.halfPriceTickets | plural: 'meia-entrada' : 'meias-entradas' }}</p>
      </div>
    </section>

    <figure class="card occupancy">
      <figcaption>
        <h3>Ocupação do local</h3>
        <p class="muted">
          {{ data.seats.total | number }} lugares · muda sozinho a cada reserva e venda
        </p>
      </figcaption>
      <div class="bar" role="list" aria-label="Lugares do local por situação">
        @for (part of parts(); track part.key; let last = $last) {
          <div
            role="listitem"
            tabindex="0"
            class="block"
            [class]="'block--' + part.key"
            [class.last]="last"
            [style.flex-grow]="part.value"
          >
            <span class="share" aria-hidden="true">{{ part.share }}</span>
            <span class="tip" aria-hidden="true">
              <strong>{{ part.value | number }} lugares</strong>
              <span>{{ part.label }} · {{ part.share }}</span>
            </span>
            <span class="visually-hidden"
              >{{ part.label }}: {{ part.value | number }} lugares, {{ part.share }}</span
            >
          </div>
        }
      </div>
      <ul class="legend" aria-label="Legenda">
        @for (key of keys; track key) {
          <li>
            <span class="swatch" [class]="'swatch--' + key" aria-hidden="true"></span
            >{{ labels[key] }}
          </li>
        }
      </ul>
    </figure>

    <section class="card" aria-labelledby="sectors-title">
      <h3 id="sectors-title">Por setor</h3>
      <!-- Eight columns scroll sideways on a phone: the box takes focus so the arrows can scroll it -->
      <div class="table-scroll" tabindex="0" role="region" aria-label="Tabela por setor">
        <table class="table">
          <thead>
            <tr>
              <th scope="col">Setor</th>
              <th scope="col">Ocupação</th>
              <th scope="col" class="number">Vendidos</th>
              <th scope="col" class="number">Reservados</th>
              <th scope="col" class="number">Livres</th>
              <th scope="col" class="number">Meias</th>
              <th scope="col" class="number">Ingressos</th>
              <th scope="col" class="number">Taxas</th>
            </tr>
          </thead>
          <tbody>
            @for (sector of data.sectors; track sector.sectorId) {
              <tr>
                <th scope="row">
                  {{ sector.name }}
                  <span class="muted price">{{ sector.price | currency }}</span>
                </th>
                <td>
                  <div class="thin" aria-hidden="true">
                    @for (part of partsOf(sector.seats); track part.key) {
                      <span
                        class="segment"
                        [class]="'segment--' + part.key"
                        [style.flex-grow]="part.value"
                      ></span>
                    }
                  </div>
                </td>
                <td class="number">{{ sector.seats.sold | number }}</td>
                <td class="number">{{ sector.seats.held | number }}</td>
                <td class="number">{{ sector.seats.available | number }}</td>
                <td class="number">{{ sector.halfPriceTickets | number }}</td>
                <td class="number">{{ sector.ticketRevenue | currency }}</td>
                <td class="number">{{ sector.serviceFees | currency }}</td>
              </tr>
            }
          </tbody>
          <tfoot>
            <tr>
              <th scope="row" colspan="2">Total</th>
              <td class="number">{{ data.seats.sold | number }}</td>
              <td class="number">{{ data.seats.held | number }}</td>
              <td class="number">{{ data.seats.available | number }}</td>
              <td class="number">{{ data.halfPriceTickets | number }}</td>
              <td class="number">{{ data.ticketRevenue | currency }}</td>
              <td class="number">{{ data.serviceFees | currency }}</td>
            </tr>
          </tfoot>
        </table>
      </div>
    </section>
  `,
  styles: `
    :host {
      /* Ordinal ramp on white: what is sold is the darkest, what is left the lightest */
      --part-sold: #1b4fa0;
      --part-held: #5b8fe0;
      --part-available: #c4d8f6;

      display: grid;
      gap: 1rem;
      container: panel / inline-size;
    }

    /* Two tiles a row, four when they fit: never one tile alone under three */
    .kpis {
      display: grid;
      grid-template-columns: repeat(2, minmax(0, 1fr));
      gap: 0.75rem;
    }

    @container panel (width >= 53rem) {
      .kpis {
        grid-template-columns: repeat(4, minmax(0, 1fr));
        gap: 1rem;
      }
    }

    .tile {
      gap: 0.25rem;
    }

    .label,
    .note {
      color: var(--color-muted);
      font-size: 0.9rem;
    }

    .value {
      font-size: 1.25rem;
      font-weight: 650;
      line-height: 1.2;
    }

    @container panel (width >= 34rem) {
      .value {
        font-size: 1.75rem;
      }
    }

    .occupancy {
      margin: 0;
    }

    .bar {
      display: flex;
      gap: 2px;
      height: 28px;
      margin-top: 0.5rem;
    }

    .block {
      position: relative;
      display: flex;
      align-items: center;
      flex-basis: 0;
      min-width: 3px;
      padding: 0 0.5rem;
      border-radius: 2px;
      container-type: inline-size;
      cursor: default;
    }

    .block:hover,
    .block:focus-visible {
      z-index: 1;
      filter: brightness(1.12);
    }

    .block:focus-visible {
      outline: 2px solid var(--color-text);
      outline-offset: 2px;
    }

    .block--sold {
      background: var(--part-sold);
      color: #fff;
    }

    .block--held {
      background: var(--part-held);
      color: #0b0b0b;
    }

    .block--available {
      background: var(--part-available);
      color: #0b0b0b;
    }

    .share {
      font-size: 0.8rem;
      font-weight: 700;
      white-space: nowrap;
    }

    /* A block too narrow for its share prints none: the tooltip and the table carry it */
    @container (width < 2.75rem) {
      .share {
        display: none;
      }
    }

    .tip {
      position: absolute;
      bottom: calc(100% + 0.5rem);
      left: 0;
      display: none;
      gap: 0.1rem;
      width: max-content;
      max-width: 14rem;
      padding: 0.45rem 0.65rem;
      border: 1px solid var(--color-border);
      border-radius: var(--radius-small);
      background: var(--color-surface-raised);
      box-shadow: 0 0.5rem 1rem rgb(0 0 0 / 16%);
      color: var(--color-text);
      font-size: 0.85rem;
    }

    .tip span {
      color: var(--color-muted);
    }

    .last .tip {
      right: 0;
      left: auto;
    }

    .block:hover .tip,
    .block:focus-visible .tip {
      display: grid;
    }

    .legend {
      display: flex;
      flex-wrap: wrap;
      gap: 0.35rem 1rem;
      margin: 0.75rem 0 0;
      padding: 0;
      list-style: none;
      color: var(--color-muted);
      font-size: 0.9rem;
    }

    .legend li {
      display: inline-flex;
      align-items: center;
      gap: 0.4rem;
    }

    .swatch {
      width: 12px;
      height: 12px;
      border-radius: 3px;
    }

    .swatch--sold,
    .segment--sold {
      background: var(--part-sold);
    }

    .swatch--held,
    .segment--held {
      background: var(--part-held);
    }

    .swatch--available,
    .segment--available {
      background: var(--part-available);
    }

    .thin {
      display: flex;
      gap: 2px;
      min-width: 6rem;
      height: 8px;
      overflow: hidden;
      border-radius: 999px;
    }

    .segment {
      flex-basis: 0;
      min-width: 2px;
    }

    .price {
      display: block;
      font-size: 0.8rem;
      font-weight: 400;
    }
  `,
})
export class SalesPanel {
  readonly report = input.required<SalesReport>();

  protected readonly keys: readonly PartKey[] = ['sold', 'held', 'available'];
  protected readonly labels = PART_LABELS;
  protected readonly parts = computed(() => this.partsOf(this.report().seats));
  protected readonly revenue = computed(() => this.money(this.report().ticketRevenue));
  protected readonly fees = computed(() => this.money(this.report().serviceFees));

  private readonly locale = inject(LOCALE_ID);
  private readonly currency = inject(DEFAULT_CURRENCY_CODE);
  private readonly exactMoney = new Intl.NumberFormat(this.locale, {
    style: 'currency',
    currency: this.currency,
  });
  private readonly shortMoney = new Intl.NumberFormat(this.locale, {
    style: 'currency',
    currency: this.currency,
    notation: 'compact',
    maximumFractionDigits: 1,
  });

  /** The seats split in that order; a part with no seats draws nothing. */
  protected partsOf(seats: SeatTotals): Part[] {
    return this.keys
      .map((key) => ({
        key,
        label: PART_LABELS[key],
        value: seats[key],
        share: shareOf(seats[key], seats.total),
      }))
      .filter((part) => part.value > 0);
  }

  private money(value: number): string {
    return (value >= SHORT_MONEY_FROM ? this.shortMoney : this.exactMoney).format(value);
  }
}

function shareOf(value: number, total: number): string {
  if (total === 0) {
    return '0%';
  }
  const percent = (value / total) * 100;
  return percent > 0 && percent < 1 ? '<1%' : `${Math.round(percent)}%`;
}
