import { DecimalPipe } from '@angular/common';
import { ChangeDetectionStrategy, Component, computed, inject, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { firstValueFrom } from 'rxjs';
import { ProblemAlert } from '../../../core/components/problem-alert';
import { ApiProblem } from '../../../core/models/api-problem';
import { VenueForm } from '../components/venue-form';
import { NewVenue } from '../models/organizer';
import { OrganizerApi } from '../services/organizer-api';

@Component({
  selector: 'app-venues-page',
  imports: [DecimalPipe, RouterLink, ProblemAlert, VenueForm],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <section class="page">
      <header class="page-header">
        <p class="eyebrow">Organizador</p>
        <h1>Meus locais</h1>
        <div class="actions">
          <a class="button button--ghost" routerLink="/organizador">Meus eventos</a>
          @if (!showForm()) {
            <button type="button" class="button button--primary" (click)="openForm()">
              Novo local
            </button>
          }
        </div>
      </header>

      @if (saved(); as saved) {
        <p class="alert alert--success" role="status">{{ saved }}</p>
      }

      @if (showForm()) {
        <app-problem-alert [problem]="problem()" />
        <app-venue-form
          [busy]="saving()"
          [cancellable]="hasVenues()"
          (submitted)="save($event)"
          (cancelled)="creating.set(false)"
        />
      }

      @if (venues.error(); as error) {
        <app-problem-alert [problem]="problemOf(error)" />
      } @else if (venues.hasValue()) {
        <ul class="grid list">
          @for (venue of venues.value(); track venue.id) {
            <li class="card">
              <h2>{{ venue.name }}</h2>
              <p class="muted">{{ venue.address }} · {{ venue.city }}</p>
              <p>
                <strong>{{ venue.seatCount | number }}</strong> lugares
              </p>
              <ul class="sectors">
                @for (sector of venue.sectors; track sector.id) {
                  <li>
                    {{ sector.name }}: {{ sector.rowCount }} fileiras ×
                    {{ sector.seatsPerRow }} assentos
                    <span class="muted">({{ sector.seatCount | number }})</span>
                  </li>
                }
              </ul>
            </li>
          }
        </ul>
      } @else {
        <p class="loading">Carregando os locais…</p>
      }
    </section>
  `,
  styles: `
    .list,
    .sectors {
      margin: 0;
      padding: 0;
      list-style: none;
    }

    .sectors {
      display: grid;
      gap: 0.2rem;
      font-size: 0.9rem;
    }
  `,
})
export class VenuesPage {
  private readonly api = inject(OrganizerApi);

  protected readonly venues = this.api.venues();
  protected readonly creating = signal(false);
  protected readonly saving = signal(false);
  protected readonly problem = signal<ApiProblem | null>(null);
  protected readonly saved = signal<string | null>(null);
  protected readonly hasVenues = computed(
    () => this.venues.hasValue() && this.venues.value().length > 0,
  );
  /** With no venue yet, the form is the page. */
  protected readonly showForm = computed(
    () => this.creating() || (this.venues.hasValue() && this.venues.value().length === 0),
  );

  protected openForm(): void {
    this.saved.set(null);
    this.problem.set(null);
    this.creating.set(true);
  }

  protected async save(venue: NewVenue): Promise<void> {
    this.saving.set(true);
    this.problem.set(null);
    try {
      const created = await firstValueFrom(this.api.createVenue(venue));
      this.creating.set(false);
      this.saved.set(
        `${created.name} salvo, com ${created.seatCount.toLocaleString('pt-BR')} lugares.`,
      );
      this.venues.reload();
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
