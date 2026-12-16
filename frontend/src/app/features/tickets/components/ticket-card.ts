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
    <article class="ticket" [class.used]="item.status === 'USED'">
      <div class="seat">
        <h3>{{ item.sectorName }}</h3>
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
      <div class="stub">
        <app-qr-code
          [value]="item.code"
          [label]="
            'QR do ingresso ' +
            item.sectorName +
            ', fileira ' +
            item.row +
            ', assento ' +
            item.number
          "
          [size]="168"
        />
      </div>
    </article>
  `,
  styles: `
    /* The ticket itself: seat on the left, the QR on the stub behind the perforation */
    .ticket {
      --stub: 12.5rem;
      --notch: 0.8rem;
      display: grid;
      grid-template-columns: minmax(0, 1fr) var(--stub);
      border: 1.5px solid var(--color-rule);
      border-radius: var(--radius);
      background: var(--color-surface);
      mask:
        radial-gradient(circle var(--notch) at calc(100% - var(--stub)) 0, #0000 98%, #000) top /
          100% 51% no-repeat,
        radial-gradient(circle var(--notch) at calc(100% - var(--stub)) 100%, #0000 98%, #000)
          bottom / 100% 51% no-repeat;
    }

    .seat {
      display: grid;
      gap: 0.45rem;
      align-content: center;
      padding: 1.2rem;
    }

    h3 {
      font-size: 2rem;
      font-weight: 900;
      font-stretch: 62%;
      line-height: 0.95;
      text-transform: uppercase;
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

    .stub {
      display: grid;
      place-items: center;
      padding: 1rem 0.75rem;
      border-left: 2px dashed var(--color-rule);
      background: var(--color-accent);
    }

    /* White around the code so any camera finds its edges */
    .stub app-qr-code {
      display: block;
      padding: 0.5rem;
      background: #fff;
    }

    .used .stub {
      background: var(--color-surface-raised);
    }

    .used .stub app-qr-code {
      opacity: 0.35;
    }

    .used h3 {
      color: var(--color-muted);
    }

    /* On a narrow phone the stub tears off downwards */
    @media (max-width: 30rem) {
      .ticket {
        grid-template-columns: minmax(0, 1fr);
        mask: none;
      }

      .seat {
        justify-items: center;
        text-align: center;
      }

      .stub {
        border-top: 2px dashed var(--color-rule);
        border-left: 0;
      }
    }
  `,
})
export class TicketCard {
  readonly ticket = input.required<Ticket>();
}
