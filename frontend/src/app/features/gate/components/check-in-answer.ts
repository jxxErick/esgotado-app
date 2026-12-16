import { DatePipe, formatDate } from '@angular/common';
import {
  ChangeDetectionStrategy,
  Component,
  LOCALE_ID,
  computed,
  inject,
  input,
} from '@angular/core';
import { CheckIn, CheckInResult } from '../models/check-in';

const VERDICTS: Readonly<Record<CheckInResult, string>> = {
  VALID: 'Válido',
  ALREADY_USED: 'Já usado',
  INVALID: 'Inválido',
};

/**
 * The answer to one read, big enough to see at arm's length: green to let the person in, red to stop them. The mark
 * and the words say the same as the color.
 */
@Component({
  selector: 'app-check-in-answer',
  imports: [DatePipe],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    @let item = answer();
    <div class="answer" [class.answer--valid]="valid()" [class.answer--refused]="!valid()">
      <p class="verdict">
        <span class="mark" aria-hidden="true">{{ valid() ? '✓' : '✕' }}</span>
        {{ verdict() }}
      </p>
      @if (item.sectorName) {
        <p class="seat">
          {{ item.sectorName }} · Fileira {{ item.row }} · Assento {{ item.number }}
        </p>
      }
      @switch (item.result) {
        @case ('VALID') {
          @if (item.ticketType === 'HALF') {
            <p class="half"><strong>Meia-entrada:</strong> confira o documento.</p>
          }
        }
        @case ('ALREADY_USED') {
          <p>Entrou {{ firstEntry() }} · {{ item.checkedInGate }}</p>
        }
        @case ('INVALID') {
          <p>{{ item.reason }}</p>
          @if (item.eventTitle) {
            <p>
              Ingresso de <strong>{{ item.eventTitle }}</strong>,
              {{ item.startsAt | date: "EEEE, d 'de' MMMM 'às' HH:mm" }}.
            </p>
          }
        }
      }
      <p class="read-at">Lido às {{ readAt() | date: 'HH:mm:ss' }}</p>
    </div>
  `,
  styles: `
    .answer {
      display: grid;
      gap: 0.35rem;
      padding: 1rem 1.15rem;
      border-radius: var(--radius);
      color: var(--color-on-accent);
      font-size: 1.05rem;
      font-weight: 600;
    }

    .answer--valid {
      background: var(--color-success);
    }

    .answer--refused {
      background: var(--color-danger);
    }

    .verdict {
      display: flex;
      align-items: center;
      gap: 0.6rem;
      font-size: clamp(2rem, 10vw, 3rem);
      font-weight: 900;
      line-height: 1.1;
      letter-spacing: 0.02em;
      text-transform: uppercase;
    }

    .seat {
      font-size: 1.25rem;
      font-weight: 800;
    }

    .half {
      justify-self: start;
      padding: 0.35rem 0.7rem;
      border-radius: var(--radius-small);
      background: var(--color-on-accent);
      color: var(--color-warning);
      font-size: 1.1rem;
    }

    .read-at {
      font-size: 0.85rem;
      font-weight: 600;
    }
  `,
})
export class CheckInAnswer {
  readonly answer = input.required<CheckIn>();
  readonly readAt = input.required<Date>();

  private readonly locale = inject(LOCALE_ID);

  protected readonly valid = computed(() => this.answer().result === 'VALID');
  protected readonly verdict = computed(() => VERDICTS[this.answer().result]);

  /** "às 20:14" on the day of the read, "em 13/01 às 20:14" before it. */
  protected readonly firstEntry = computed(() => {
    const at = this.answer().checkedInAt;
    if (!at) {
      return '';
    }
    const sameDay =
      formatDate(at, 'yyyy-MM-dd', this.locale) ===
      formatDate(this.readAt(), 'yyyy-MM-dd', this.locale);
    return sameDay
      ? `às ${formatDate(at, 'HH:mm', this.locale)}`
      : `em ${formatDate(at, "dd/MM 'às' HH:mm", this.locale)}`;
  });
}
