import { CurrencyPipe, DatePipe } from '@angular/common';
import { ChangeDetectionStrategy, Component, input } from '@angular/core';
import { RouterLink } from '@angular/router';
import { categoryLabel } from '../../../core/models/event-category';
import { ShowcaseEvent } from '../models/showcase';

@Component({
  selector: 'app-event-card',
  imports: [CurrencyPipe, DatePipe, RouterLink],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    @let item = event();
    <article class="card">
      <div class="tags">
        <span class="badge badge--info">{{ categoryLabel(item.category) }}</span>
        @if (item.waitingRoomEnabled) {
          <span class="badge badge--warning">Fila virtual</span>
        }
      </div>
      <h3>
        <a [routerLink]="['/eventos', item.id]">{{ item.title }}</a>
      </h3>
      <p class="when">
        <time [attr.datetime]="item.startsAt">{{
          item.startsAt | date: "EEE, d 'de' MMM 'de' y 'às' HH:mm"
        }}</time>
      </p>
      <p class="muted">{{ item.venueName }} · {{ item.city }}</p>
      @if (item.priceFrom !== null) {
        <p class="price">
          a partir de <strong>{{ item.priceFrom | currency }}</strong>
        </p>
      }
    </article>
  `,
  styles: `
    .card {
      position: relative;
      height: 100%;
      align-content: start;
    }

    .tags {
      display: flex;
      flex-wrap: wrap;
      gap: 0.4rem;
    }

    h3 a {
      color: var(--color-text);
      text-decoration: none;
    }

    /* The whole card opens the event */
    h3 a::after {
      content: '';
      position: absolute;
      inset: 0;
    }

    .card:hover,
    .card:focus-within {
      border-color: var(--color-accent);
    }

    .price strong {
      font-size: 1.1rem;
    }
  `,
})
export class EventCard {
  readonly event = input.required<ShowcaseEvent>();

  protected readonly categoryLabel = categoryLabel;
}
