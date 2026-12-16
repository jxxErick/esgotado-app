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
    <article class="ticket">
      <div class="body">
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
      </div>
      <div class="stub" aria-hidden="true">
        <span class="day">{{ item.startsAt | date: 'd' }}</span>
        <span class="month">{{ item.startsAt | date: 'MMM' }}</span>
        <span class="hour">{{ item.startsAt | date: 'HH:mm' }}</span>
      </div>
    </article>
  `,
  styles: `
    /* A ticket: the stub with the date sits behind a perforation with a notch at each end */
    .ticket {
      --stub: 5.75rem;
      --notch: 0.7rem;
      position: relative;
      display: grid;
      grid-template-columns: minmax(0, 1fr) var(--stub);
      height: 100%;
      border: 1.5px solid var(--color-rule);
      border-radius: var(--radius);
      background: var(--color-surface);
      mask:
        radial-gradient(circle var(--notch) at calc(100% - var(--stub)) 0, #0000 98%, #000) top /
          100% 51% no-repeat,
        radial-gradient(circle var(--notch) at calc(100% - var(--stub)) 100%, #0000 98%, #000)
          bottom / 100% 51% no-repeat;
      transition: transform 0.25s var(--ease);
    }

    .ticket:hover,
    .ticket:focus-within {
      transform: translateY(-3px) rotate(-0.4deg);
    }

    .body {
      display: grid;
      gap: 0.55rem;
      align-content: start;
      padding: 1.1rem 1.1rem 1.15rem;
    }

    .tags {
      display: flex;
      flex-wrap: wrap;
      gap: 0.4rem;
    }

    h3 {
      font-size: 1.55rem;
      font-weight: 850;
      font-stretch: 68%;
      line-height: 1;
      text-transform: uppercase;
    }

    h3 a {
      color: var(--color-text);
      text-decoration: none;
    }

    /* The whole ticket opens the event */
    h3 a::after {
      content: '';
      position: absolute;
      inset: 0;
    }

    .ticket:hover h3 a {
      color: var(--color-accent-soft);
    }

    .price strong {
      font-size: 1.15rem;
    }

    .stub {
      display: grid;
      align-content: center;
      justify-items: center;
      gap: 0.15rem;
      padding: 0.75rem 0.25rem;
      border-left: 2px dashed var(--color-field);
      background: var(--color-accent);
      color: var(--color-on-accent);
      font-family: var(--display);
      text-transform: uppercase;
      line-height: 1;
    }

    .day {
      font-size: 2.6rem;
      font-weight: 900;
      font-stretch: 62%;
    }

    .month {
      font-size: 1.05rem;
      font-weight: 800;
      font-stretch: 75%;
      letter-spacing: 0.06em;
    }

    .hour {
      margin-top: 0.45rem;
      font-size: 0.85rem;
      font-weight: 700;
      font-stretch: 85%;
    }

    @media (prefers-reduced-motion: reduce) {
      .ticket:hover,
      .ticket:focus-within {
        transform: none;
      }
    }
  `,
})
export class EventCard {
  readonly event = input.required<ShowcaseEvent>();

  protected readonly categoryLabel = categoryLabel;
}
