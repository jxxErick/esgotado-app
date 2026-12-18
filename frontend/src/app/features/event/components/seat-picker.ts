import { CurrencyPipe, formatCurrency } from '@angular/common';
import {
  ChangeDetectionStrategy,
  Component,
  ElementRef,
  LOCALE_ID,
  computed,
  inject,
  input,
  output,
  signal,
} from '@angular/core';
import { PluralPipe } from '../../../core/pipes/plural.pipe';
import { SEAT_VIEW_WORDS, SeatPick, SeatState, SeatView, SectorSeats } from '../models/seat-map';

const CELL = 28;
const SEAT = 22;
const ROW_LABEL = 30;
/** With a mouse, a sector wider than its box shrinks down to this share of its size before the map scrolls. */
const SMALLEST_SCALE = 0.8;

interface SeatSpot {
  readonly seat: SeatState;
  readonly pick: SeatPick;
  readonly x: number;
  readonly label: string;
}

interface SeatRow {
  readonly label: string;
  readonly y: number;
  readonly spots: readonly SeatSpot[];
}

interface SectorLayout {
  readonly sector: SectorSeats;
  readonly rows: readonly SeatRow[];
  readonly width: number;
  readonly height: number;
}

/**
 * The seat map in SVG (RF07): one group per sector, one row per line of seats. The keyboard has one stop in the
 * map; arrows walk the seats (across sectors too), Home and End jump to the ends of a row, Space or Enter picks.
 */
@Component({
  selector: 'app-seat-picker',
  imports: [CurrencyPipe, PluralPipe],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <div class="stage" aria-hidden="true">Palco</div>
    @for (layout of layouts(); track layout.sector.sectorId) {
      <section class="sector" [attr.aria-labelledby]="'sector-' + layout.sector.sectorId">
        <header>
          <h3 [id]="'sector-' + layout.sector.sectorId">{{ layout.sector.name }}</h3>
          <span>{{ layout.sector.price | currency }}</span>
          <span class="muted">{{ layout.sector.availableSeats | plural: 'livre' : 'livres' }}</span>
        </header>
        <div class="scroll">
          <svg
            [attr.width]="layout.width"
            [attr.height]="layout.height"
            [style.min-width.px]="layout.width * smallestScale"
            [attr.viewBox]="'0 0 ' + layout.width + ' ' + layout.height"
            role="group"
            [attr.aria-label]="'Assentos do setor ' + layout.sector.name"
          >
            @for (row of layout.rows; track row.label) {
              <text class="row-label" x="2" [attr.y]="row.y + 16" aria-hidden="true">
                {{ row.label }}
              </text>
              @for (spot of row.spots; track spot.seat.seatId) {
                @let view = viewOf(spot.seat);
                <g
                  [attr.class]="'seat seat--' + view"
                  [attr.data-seat-id]="spot.seat.seatId"
                  [attr.transform]="'translate(' + spot.x + ' ' + row.y + ')'"
                  role="checkbox"
                  [attr.aria-checked]="view === 'chosen' || view === 'mine'"
                  [attr.aria-disabled]="!isPickable(view)"
                  [attr.aria-label]="spot.label + ', ' + words[view]"
                  [attr.tabindex]="spot.seat.seatId === tabStop() ? 0 : -1"
                  (click)="pick(spot)"
                  (keydown)="onKeydown($event, spot)"
                >
                  <rect [attr.width]="seatSize" [attr.height]="seatSize" rx="6" />
                  @switch (view) {
                    @case ('sold') {
                      <path d="M7 7l8 8M15 7l-8 8" />
                    }
                    @case ('held') {
                      <circle cx="11" cy="11" r="3" />
                    }
                    @case ('chosen') {
                      <path d="M6 11.5l3.5 3.5L16 8" />
                    }
                    @case ('mine') {
                      <path d="M6 11.5l3.5 3.5L16 8" />
                    }
                  }
                </g>
              }
            }
          </svg>
        </div>
      </section>
    }
  `,
  styles: `
    :host {
      display: grid;
      gap: 1rem;
    }

    .stage {
      padding: 0.45rem;
      border-radius: 0 0 50% 50% / 0 0 100% 100%;
      background: linear-gradient(var(--color-surface-raised), transparent);
      color: var(--color-muted);
      font-size: 0.8rem;
      letter-spacing: 0.3em;
      text-align: center;
      text-transform: uppercase;
    }

    .sector {
      display: grid;
      gap: 0.5rem;
    }

    .sector header {
      display: flex;
      flex-wrap: wrap;
      align-items: baseline;
      gap: 0.25rem 0.75rem;
    }

    .scroll {
      overflow-x: auto;
      padding: 4px;
    }

    svg {
      display: block;
    }

    /* With a mouse, a sector a little wider than its box shrinks to fit, down to the min-width, instead of hiding its
       last seats behind the scroll; with a finger, the seats keep their size and the map scrolls */
    @media (pointer: fine) {
      svg {
        max-width: 100%;
        height: auto;
      }
    }

    .row-label {
      fill: var(--color-muted);
      font-size: 12px;
      font-weight: 700;
    }
  `,
})
export class SeatPicker {
  readonly sectors = input.required<readonly SectorSeats[]>();
  readonly chosen = input<ReadonlySet<string>>(new Set());
  readonly mine = input<ReadonlySet<string>>(new Set());
  readonly picked = output<SeatPick>();

  private readonly host = inject<ElementRef<HTMLElement>>(ElementRef);
  private readonly locale = inject(LOCALE_ID);
  private readonly focusId = signal<string | null>(null);

  protected readonly seatSize = SEAT;
  protected readonly smallestScale = SMALLEST_SCALE;
  protected readonly words = SEAT_VIEW_WORDS;

  protected readonly layouts = computed(() =>
    this.sectors().map((sector) => this.layoutOf(sector)),
  );

  /** Every row of the map in reading order, for the arrow keys. */
  private readonly grid = computed(() => {
    const lines = this.layouts().flatMap((layout) =>
      layout.rows.map((row) => row.spots.map((spot) => spot.seat.seatId)),
    );
    const positions = new Map<string, { line: number; column: number }>();
    lines.forEach((line, lineIndex) =>
      line.forEach((seatId, column) => positions.set(seatId, { line: lineIndex, column })),
    );
    return { lines, positions };
  });

  /** The one seat the Tab key lands on: the last one touched, or the first of the map. */
  protected readonly tabStop = computed(() => {
    const focused = this.focusId();
    const { lines, positions } = this.grid();
    return focused && positions.has(focused) ? focused : (lines[0]?.[0] ?? null);
  });

  protected viewOf(seat: SeatState): SeatView {
    if (this.mine().has(seat.seatId)) {
      return 'mine';
    }
    if (seat.status === 'SOLD') {
      return 'sold';
    }
    if (seat.status === 'HELD') {
      return 'held';
    }
    return this.chosen().has(seat.seatId) ? 'chosen' : 'available';
  }

  protected isPickable(view: SeatView): boolean {
    return view === 'available' || view === 'chosen';
  }

  protected pick(spot: SeatSpot): void {
    this.focusId.set(spot.seat.seatId);
    if (this.isPickable(this.viewOf(spot.seat))) {
      this.picked.emit(spot.pick);
    }
  }

  protected onKeydown(event: KeyboardEvent, spot: SeatSpot): void {
    if (event.key === ' ' || event.key === 'Enter') {
      event.preventDefault();
      this.pick(spot);
      return;
    }
    const target = this.neighbour(spot.seat.seatId, event.key);
    if (target) {
      event.preventDefault();
      this.focusId.set(target);
      this.host.nativeElement.querySelector<SVGGElement>(`[data-seat-id="${target}"]`)?.focus();
    }
  }

  private neighbour(seatId: string, key: string): string | undefined {
    const { lines, positions } = this.grid();
    const at = positions.get(seatId);
    if (!at) {
      return undefined;
    }
    const line = lines[at.line];
    const nearIn = (other: readonly string[] | undefined) =>
      other ? other[Math.min(at.column, other.length - 1)] : undefined;
    switch (key) {
      case 'ArrowRight':
        return line[Math.min(at.column + 1, line.length - 1)];
      case 'ArrowLeft':
        return line[Math.max(at.column - 1, 0)];
      case 'Home':
        return line[0];
      case 'End':
        return line[line.length - 1];
      case 'ArrowDown':
        return nearIn(lines[at.line + 1]);
      case 'ArrowUp':
        return nearIn(lines[at.line - 1]);
      default:
        return undefined;
    }
  }

  private layoutOf(sector: SectorSeats): SectorLayout {
    const price = formatCurrency(sector.price, this.locale, 'R$', 'BRL');
    const seatsByRow = new Map<string, SeatState[]>();
    sector.seats.forEach((seat) => {
      const row = seatsByRow.get(seat.row) ?? [];
      row.push(seat);
      seatsByRow.set(seat.row, row);
    });
    const rows = [...seatsByRow.entries()].map(([label, seats], index) => ({
      label,
      y: index * CELL,
      spots: seats.map((seat, column) => ({
        seat,
        x: ROW_LABEL + column * CELL,
        label: `${sector.name}, fileira ${seat.row}, assento ${seat.number}, ${price}`,
        pick: {
          seatId: seat.seatId,
          sectorName: sector.name,
          row: seat.row,
          number: seat.number,
          price: sector.price,
        },
      })),
    }));
    const widest = Math.max(0, ...rows.map((row) => row.spots.length));
    return {
      sector,
      rows,
      width: ROW_LABEL + widest * CELL,
      height: Math.max(rows.length * CELL - (CELL - SEAT), SEAT),
    };
  }
}
