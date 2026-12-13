import { DatePipe } from '@angular/common';
import { ChangeDetectionStrategy, Component, input } from '@angular/core';
import { QrCode } from '../../../core/components/qr-code';
import { Ticket } from '../models/ticket';

@Component({
  selector: 'app-ticket-card',
  imports: [DatePipe, QrCode],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    @let item = ticket();
    <article class="card ticket" [class.used]="item.status === 'USED'">
      <div class="seat">
        <p class="eyebrow">{{ item.sectorName }}</p>
        <p class="place">Fileira {{ item.row }} · Assento {{ item.number }}</p>
        <p>
          @if (item.status === 'VALID') {
            <span class="badge badge--success">Válido</span>
          } @else {
            <span class="badge badge--muted">Usado em {{ item.checkedInAt | date: 'short' }}</span>
          }
          @if (item.ticketType === 'HALF') {
            <span class="badge badge--warning">Meia</span>
          }
        </p>
        @if (item.ticketType === 'HALF') {
          <p class="muted small">Leve o documento da meia-entrada: a portaria confere.</p>
        }
      </div>
      <app-qr-code
        [value]="item.code"
        [label]="
          'QR do ingresso ' + item.sectorName + ', fileira ' + item.row + ', assento ' + item.number
        "
        [size]="168"
      />
    </article>
  `,
  styles: `
    .ticket {
      grid-template-columns: minmax(0, 1fr) auto;
      align-items: center;
      gap: 1rem;
    }

    @media (max-width: 26rem) {
      .ticket {
        grid-template-columns: minmax(0, 1fr);
        justify-items: center;
        text-align: center;
      }
    }

    .seat {
      display: grid;
      gap: 0.35rem;
    }

    .place {
      font-size: 1.2rem;
      font-weight: 800;
    }

    .badge + .badge {
      margin-left: 0.4rem;
    }

    .small {
      font-size: 0.85rem;
    }

    .used app-qr-code {
      opacity: 0.35;
    }
  `,
})
export class TicketCard {
  readonly ticket = input.required<Ticket>();
}
