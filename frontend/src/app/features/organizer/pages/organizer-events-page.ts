import { DatePipe } from '@angular/common';
import { ChangeDetectionStrategy, Component, computed, inject } from '@angular/core';
import { RouterLink } from '@angular/router';
import { ProblemAlert } from '../../../core/components/problem-alert';
import { ApiProblem } from '../../../core/models/api-problem';
import { OrganizerEvent } from '../models/organizer';
import { OrganizerApi } from '../services/organizer-api';

@Component({
  selector: 'app-organizer-events-page',
  imports: [DatePipe, RouterLink, ProblemAlert],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <section class="page">
      <header class="page-header">
        <p class="eyebrow">Organizador</p>
        <h1>Meus eventos</h1>
        <div class="actions">
          <a class="button button--primary" routerLink="/organizador/eventos/novo">Novo evento</a>
          <a class="button" routerLink="/organizador/locais">Meus locais</a>
        </div>
      </header>
      @if (events.error(); as error) {
        <app-problem-alert [problem]="problemOf(error)" />
      } @else if (events.hasValue()) {
        @if (sorted().length === 0) {
          <p class="empty">
            Você ainda não criou eventos. Cadastre um
            <a routerLink="/organizador/locais">local</a> e depois crie o evento nele.
          </p>
        } @else {
          <ul class="grid list">
            @for (event of sorted(); track event.id) {
              <li class="card">
                <p>
                  @if (event.status === 'PUBLISHED') {
                    <span class="badge badge--success">À venda</span>
                  } @else {
                    <span class="badge badge--muted">Rascunho</span>
                  }
                </p>
                <h2>
                  <a [routerLink]="['/organizador/eventos', event.id]">{{ event.title }}</a>
                </h2>
                <p class="muted">
                  {{ event.startsAt | date: "d 'de' MMM 'de' y 'às' HH:mm" }} ·
                  {{ event.venueName }} ·
                  {{ event.city }}
                </p>
                @if (event.status === 'DRAFT') {
                  <p class="muted small">
                    {{ pricedCount(event) }} de {{ event.prices.length }} setores com preço
                  </p>
                }
              </li>
            }
          </ul>
        }
      } @else {
        <p class="loading">Carregando os eventos…</p>
      }
    </section>
  `,
  styles: `
    .list {
      margin: 0;
      padding: 0;
      list-style: none;
    }

    h2 a {
      color: var(--color-text);
    }

    .small {
      font-size: 0.85rem;
    }
  `,
})
export class OrganizerEventsPage {
  protected readonly events = inject(OrganizerApi).events();
  protected readonly sorted = computed(() =>
    this.events.hasValue()
      ? [...this.events.value()].sort((a, b) => Date.parse(a.startsAt) - Date.parse(b.startsAt))
      : [],
  );

  protected pricedCount(event: OrganizerEvent): number {
    return event.prices.filter((price) => price.price !== null).length;
  }

  protected problemOf(error: unknown): ApiProblem {
    return ApiProblem.from(error);
  }
}
