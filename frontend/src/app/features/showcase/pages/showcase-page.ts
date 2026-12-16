import { ChangeDetectionStrategy, Component, computed, effect, inject, input } from '@angular/core';
import { FormControl, FormGroup, ReactiveFormsModule } from '@angular/forms';
import { Router, RouterLink } from '@angular/router';
import { ProblemAlert } from '../../../core/components/problem-alert';
import { ApiProblem } from '../../../core/models/api-problem';
import {
  EVENT_CATEGORIES,
  EventCategory,
  isEventCategory,
} from '../../../core/models/event-category';
import { PluralPipe } from '../../../core/pipes/plural.pipe';
import { EventCard } from '../components/event-card';
import { ShowcaseQuery } from '../models/showcase';
import { ShowcaseApi } from '../services/showcase-api';

/** The public showcase with search (RF05). The search lives in the address, so it can be shared or reloaded. */
@Component({
  selector: 'app-showcase-page',
  imports: [ReactiveFormsModule, RouterLink, EventCard, ProblemAlert, PluralPipe],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <section class="hero">
      <h1>Ingressos que não somem <span>na hora H</span></h1>
      <p>Fila virtual justa, mapa de assentos ao vivo e nenhum lugar vendido duas vezes.</p>
    </section>

    <form class="search card" role="search" [formGroup]="form" (ngSubmit)="search()">
      <div class="field grow">
        <label for="search-text">O que você procura?</label>
        <input
          id="search-text"
          type="search"
          formControlName="text"
          placeholder="Banda, peça, festival…"
        />
      </div>
      <div class="field">
        <label for="search-category">Categoria</label>
        <select id="search-category" formControlName="category">
          <option value="">Todas</option>
          @for (option of categories; track option.value) {
            <option [value]="option.value">{{ option.label }}</option>
          }
        </select>
      </div>
      <div class="field">
        <label for="search-city">Cidade</label>
        <input id="search-city" type="text" formControlName="city" placeholder="Qualquer cidade" />
      </div>
      <button type="submit" class="button button--primary">Buscar</button>
    </form>

    <section class="events" aria-labelledby="events-title" [attr.aria-busy]="result.isLoading()">
      <h2 id="events-title">À venda</h2>
      @if (result.error(); as error) {
        <app-problem-alert [problem]="problemOf(error)">
          <div class="actions">
            <button type="button" class="button button--small" (click)="result.reload()">
              Tentar de novo
            </button>
          </div>
        </app-problem-alert>
      } @else if (result.hasValue()) {
        @let found = result.value();
        @if (found.events.length === 0) {
          <p class="empty">
            @if (searching()) {
              Nenhum evento encontrado. Tente outra busca.
            } @else {
              Nenhum evento à venda por enquanto. Volte daqui a pouco!
            }
          </p>
        } @else {
          <p class="muted">{{ found.totalEvents | plural: 'evento' : 'eventos' }}</p>
          <div class="grid">
            @for (event of found.events; track event.id) {
              <app-event-card [event]="event" />
            }
          </div>
          @if (found.totalPages > 1) {
            <nav class="pages actions" aria-label="Páginas">
              @if (found.page > 0) {
                <a
                  class="button button--small"
                  routerLink="/"
                  [queryParams]="pageParams(found.page - 1)"
                  queryParamsHandling="merge"
                >
                  Anterior
                </a>
              }
              <span>Página {{ found.page + 1 }} de {{ found.totalPages }}</span>
              @if (found.page + 1 < found.totalPages) {
                <a
                  class="button button--small"
                  routerLink="/"
                  [queryParams]="pageParams(found.page + 1)"
                  queryParamsHandling="merge"
                >
                  Próxima
                </a>
              }
            </nav>
          }
        }
      } @else {
        <p class="loading">Carregando os eventos…</p>
      }
    </section>
  `,
  styles: `
    :host {
      display: grid;
      gap: 1.5rem;
    }

    .hero {
      display: grid;
      gap: 0.9rem;
      padding: 1.75rem 0 1.25rem;
      border-bottom: 3px solid var(--color-rule);
    }

    .hero h1 {
      max-width: 15ch;
      font-size: clamp(2.9rem, 8.5vw, 5.75rem);
      font-weight: 900;
      font-stretch: 62%;
      line-height: 0.9;
    }

    .hero h1 span {
      color: var(--color-accent);
    }

    .hero p {
      max-width: 52ch;
      font-size: 1.2rem;
      font-weight: 500;
    }

    .search {
      grid-template-columns: repeat(auto-fit, minmax(min(100%, 11rem), 1fr));
      align-items: end;
    }

    .search .grow {
      grid-column: span 2;
    }

    @media (max-width: 40rem) {
      .search .grow {
        grid-column: auto;
      }
    }

    .events {
      display: grid;
      gap: 1rem;
    }

    .pages {
      justify-content: center;
    }
  `,
})
export class ShowcasePage {
  // The router binds the query parameters of the address
  readonly q = input<string>();
  readonly categoria = input<string>();
  readonly cidade = input<string>();
  readonly pagina = input<string>();

  private readonly router = inject(Router);

  protected readonly categories = EVENT_CATEGORIES;
  protected readonly query = computed<ShowcaseQuery>(() => ({
    text: this.q()?.trim() ?? '',
    category: isEventCategory(this.categoria()) ? (this.categoria() as EventCategory) : '',
    city: this.cidade()?.trim() ?? '',
    page: Math.max(0, (Number.parseInt(this.pagina() ?? '1', 10) || 1) - 1),
  }));
  protected readonly searching = computed(() => {
    const { text, category, city } = this.query();
    return Boolean(text || category || city);
  });
  protected readonly result = inject(ShowcaseApi).search(this.query);
  protected readonly form = new FormGroup({
    text: new FormControl('', { nonNullable: true }),
    category: new FormControl<EventCategory | ''>('', { nonNullable: true }),
    city: new FormControl('', { nonNullable: true }),
  });

  constructor() {
    // The form shows what the address searches for, also after going back in the history
    effect(() => {
      const { text, category, city } = this.query();
      this.form.setValue({ text, category, city });
    });
  }

  protected search(): void {
    const { text, category, city } = this.form.getRawValue();
    void this.router.navigate(['/'], {
      queryParams: {
        q: text.trim() || null,
        categoria: category || null,
        cidade: city.trim() || null,
      },
    });
  }

  /** Pages are counted from 1 in the address. */
  protected pageParams(page: number): Record<string, number | null> {
    return { pagina: page === 0 ? null : page + 1 };
  }

  protected problemOf(error: unknown): ApiProblem {
    return ApiProblem.from(error);
  }
}
