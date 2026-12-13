import { ChangeDetectionStrategy, Component, inject, signal } from '@angular/core';
import { Router, RouterLink } from '@angular/router';
import { firstValueFrom } from 'rxjs';
import { ProblemAlert } from '../../../core/components/problem-alert';
import { ApiProblem } from '../../../core/models/api-problem';
import { EventForm } from '../components/event-form';
import { NewEvent } from '../models/organizer';
import { OrganizerApi } from '../services/organizer-api';

@Component({
  selector: 'app-new-event-page',
  imports: [RouterLink, ProblemAlert, EventForm],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <section class="page">
      <header class="page-header">
        <p class="eyebrow">Organizador</p>
        <h1>Novo evento</h1>
        <p class="muted">
          O evento nasce como rascunho: os preços vêm depois, e as vendas abrem quando você
          publicar.
        </p>
      </header>
      @if (venues.error(); as error) {
        <app-problem-alert [problem]="problemOf(error)" />
      } @else if (venues.hasValue()) {
        @if (venues.value().length === 0) {
          <p class="empty">
            Primeiro cadastre o local do evento em
            <a routerLink="/organizador/locais">Meus locais</a>.
          </p>
        } @else {
          <app-problem-alert [problem]="problem()" />
          <app-event-form
            [venues]="venues.value()"
            [busy]="saving()"
            (submitted)="create($event)"
          />
        }
      } @else {
        <p class="loading">Carregando os locais…</p>
      }
    </section>
  `,
})
export class NewEventPage {
  private readonly api = inject(OrganizerApi);
  private readonly router = inject(Router);

  protected readonly venues = this.api.venues();
  protected readonly saving = signal(false);
  protected readonly problem = signal<ApiProblem | null>(null);

  protected async create(event: NewEvent): Promise<void> {
    this.saving.set(true);
    this.problem.set(null);
    try {
      const created = await firstValueFrom(this.api.createEvent(event));
      await this.router.navigate(['/organizador/eventos', created.id]);
    } catch (error) {
      this.problem.set(ApiProblem.from(error));
    } finally {
      this.saving.set(false);
    }
  }

  protected problemOf(error: unknown): ApiProblem {
    return ApiProblem.from(error);
  }
}
