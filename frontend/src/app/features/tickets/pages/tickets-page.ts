import { DatePipe } from '@angular/common';
import { ChangeDetectionStrategy, Component, computed, inject } from '@angular/core';
import { RouterLink } from '@angular/router';
import { ProblemAlert } from '../../../core/components/problem-alert';
import { ApiProblem } from '../../../core/models/api-problem';
import { PluralPipe } from '../../../core/pipes/plural.pipe';
import { TicketCard } from '../components/ticket-card';
import { byEvent } from '../models/ticket';
import { TicketsApi } from '../services/tickets-api';

/** The customer's tickets with their QR codes, by event (RF21). */
@Component({
  selector: 'app-tickets-page',
  imports: [DatePipe, RouterLink, ProblemAlert, PluralPipe, TicketCard],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <section class="page">
      <header class="page-header">
        <h1>Meus ingressos</h1>
        <p class="muted">Mostre o QR na entrada. Cada ingresso entra uma vez só.</p>
      </header>
      @if (tickets.error(); as error) {
        <app-problem-alert [problem]="problemOf(error)">
          <div class="actions">
            <button type="button" class="button button--small" (click)="tickets.reload()">
              Tentar de novo
            </button>
          </div>
        </app-problem-alert>
      } @else if (tickets.hasValue()) {
        @for (group of groups(); track group.eventId) {
          <section class="event" [attr.aria-labelledby]="'event-' + group.eventId">
            <header>
              <h2 [id]="'event-' + group.eventId">{{ group.eventTitle }}</h2>
              <p class="muted when">
                {{ group.startsAt | date: "EEEE, d 'de' MMMM 'às' HH:mm" }} ·
                {{ group.venueName }} · {{ group.city }} ·
                {{ group.tickets.length | plural: 'ingresso' : 'ingressos' }}
              </p>
            </header>
            <div class="grid">
              @for (ticket of group.tickets; track ticket.ticketId) {
                <app-ticket-card [ticket]="ticket" />
              }
            </div>
          </section>
        } @empty {
          <p class="empty">
            Você ainda não tem ingressos. Eles aparecem aqui assim que o pagamento é aprovado.
            <a routerLink="/">Ver a vitrine</a>
          </p>
        }
      } @else {
        <p class="loading">Carregando os ingressos…</p>
      }
    </section>
  `,
  styles: `
    .event {
      display: grid;
      gap: 0.75rem;
    }

    /* A ticket with its stub needs more room than a showcase card */
    .grid {
      grid-template-columns: repeat(auto-fill, minmax(min(100%, 27rem), 1fr));
    }
  `,
})
export class TicketsPage {
  protected readonly tickets = inject(TicketsApi).mine();
  protected readonly groups = computed(() =>
    this.tickets.hasValue() ? byEvent(this.tickets.value()) : [],
  );

  protected problemOf(error: unknown): ApiProblem {
    return ApiProblem.from(error);
  }
}
