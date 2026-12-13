import { ChangeDetectionStrategy, Component } from '@angular/core';
import { SeatView } from '../models/seat-map';

/** What each seat color means; the marks inside the seats tell the same without color. */
@Component({
  selector: 'app-seat-legend',
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <ul aria-label="Legenda do mapa">
      @for (item of items; track item.view) {
        <li>
          <svg
            width="18"
            height="18"
            viewBox="0 0 22 22"
            aria-hidden="true"
            [attr.class]="'seat seat--' + item.view"
          >
            <rect width="22" height="22" rx="6" />
            @switch (item.view) {
              @case ('sold') {
                <path d="M7 7l8 8M15 7l-8 8" />
              }
              @case ('held') {
                <circle cx="11" cy="11" r="3" />
              }
              @case ('available') {}
              @default {
                <path d="M6 11.5l3.5 3.5L16 8" />
              }
            }
          </svg>
          {{ item.label }}
        </li>
      }
    </ul>
  `,
  styles: `
    ul {
      display: flex;
      flex-wrap: wrap;
      gap: 0.4rem 1.1rem;
      margin: 0;
      padding: 0;
      list-style: none;
      color: var(--color-muted);
      font-size: 0.9rem;
    }

    li {
      display: inline-flex;
      align-items: center;
      gap: 0.4rem;
    }
  `,
})
export class SeatLegend {
  protected readonly items: readonly { readonly view: SeatView; readonly label: string }[] = [
    { view: 'available', label: 'Livre' },
    { view: 'chosen', label: 'Sua escolha' },
    { view: 'mine', label: 'Reservado por você' },
    { view: 'held', label: 'Reservado' },
    { view: 'sold', label: 'Vendido' },
  ];
}
