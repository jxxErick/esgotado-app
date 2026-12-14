import { DatePipe } from '@angular/common';
import {
  ChangeDetectionStrategy,
  Component,
  DestroyRef,
  computed,
  effect,
  inject,
  input,
  signal,
  untracked,
} from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { Title } from '@angular/platform-browser';
import { Router, RouterLink } from '@angular/router';
import { ProblemAlert } from '../../../core/components/problem-alert';
import { ApiProblem } from '../../../core/models/api-problem';
import { PluralPipe } from '../../../core/pipes/plural.pipe';
import { WaitingRoomStatus } from '../models/waiting-room';
import { EventApi } from '../services/event-api';
import { QueuePassMemory } from '../services/queue-pass-memory';
import { WaitingRoomApi } from '../services/waiting-room-api';

/** After a lost answer the place is still there: ask again in a moment. */
const RETRY_MS = 5000;
/** Answers that close the room for this customer: no line in this event, sales over, no such event, no login. */
const FINAL_STATUSES: readonly number[] = [401, 403, 404, 422];

interface Place {
  readonly position: number;
  readonly estimatedWaitSeconds: number;
}

/**
 * The waiting room of an event with a virtual queue (RF24, RF25): the place in line moves batch by batch, and once the
 * customer's batch goes in, the pass goes to the tab and the seat map opens.
 */
@Component({
  selector: 'app-waiting-room-page',
  imports: [DatePipe, RouterLink, PluralPipe, ProblemAlert],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <section class="page room">
      <header class="page-header">
        <div class="actions"><span class="badge badge--warning">Fila virtual</span></div>
        <h1>Sala de espera</h1>
        @if (event.hasValue()) {
          @let detail = event.value();
          <p class="muted">
            {{ detail.title }} ·
            <time [attr.datetime]="detail.startsAt">{{
              detail.startsAt | date: "EEEE, d 'de' MMMM 'às' HH:mm"
            }}</time>
          </p>
        }
      </header>

      @if (closed()) {
        <app-problem-alert [problem]="problem()">
          <div class="actions">
            <a class="button button--small" [routerLink]="['/eventos', id()]"
              >Voltar para o evento</a
            >
          </div>
        </app-problem-alert>
      } @else if (place(); as place) {
        <div class="card spot">
          <p class="place" role="status">
            <span>Você é o</span>
            <strong class="position">{{ place.position }}º</strong>
            <span>da fila</span>
          </p>
          @if (firstPosition() > 1) {
            <progress
              [max]="firstPosition() - 1"
              [value]="moved()"
              aria-label="Quanto você já andou na fila"
            ></progress>
          }
          <dl class="facts">
            <div>
              <dt>Na sua frente</dt>
              <dd>{{ ahead() === 0 ? 'Ninguém' : (ahead() | plural: 'pessoa' : 'pessoas') }}</dd>
            </div>
            <div>
              <dt>Tempo estimado</dt>
              <dd>{{ waitText() }}</dd>
            </div>
          </dl>
          @if (moved() > 0) {
            <p>Você já andou {{ moved() | plural: 'posição' : 'posições' }} desde que entrou.</p>
          }
          @if (problem(); as problem) {
            <p class="alert alert--warning">
              {{ problem.detail }} Seu lugar continua guardado; tentando de novo.
            </p>
          }
          <p class="muted small">Atualizado às {{ checkedAt() | date: 'HH:mm:ss' }}</p>
        </div>
        <p class="muted note">
          Pode deixar esta página aberta: quando chegar sua vez, você vai direto para o mapa de
          assentos. Se recarregar a página, seu lugar continua guardado.
        </p>
      } @else if (problem(); as problem) {
        <app-problem-alert [problem]="problem" />
        <p class="loading">Tentando entrar na fila de novo…</p>
      } @else {
        <p class="loading">Entrando na fila…</p>
      }
    </section>
  `,
  styles: `
    .room {
      max-width: 36rem;
      margin-inline: auto;
    }

    .spot {
      justify-items: center;
      text-align: center;
    }

    .place {
      display: grid;
      justify-items: center;
      color: var(--color-muted);
    }

    .position {
      color: var(--color-text);
      font-size: clamp(3rem, 14vw, 4.5rem);
      line-height: 1.1;
      font-variant-numeric: tabular-nums;
    }

    progress {
      width: 100%;
      height: 0.6rem;
      accent-color: var(--color-accent);
    }

    .facts {
      display: grid;
      grid-template-columns: repeat(2, minmax(0, 1fr));
      gap: 0.75rem;
      width: 100%;
      margin: 0;
    }

    .facts div {
      display: grid;
      gap: 0.2rem;
      padding: 0.6rem;
      border: 1px solid var(--color-border);
      border-radius: var(--radius);
    }

    .facts dt {
      color: var(--color-muted);
      font-size: 0.85rem;
    }

    .facts dd {
      margin: 0;
      font-weight: 700;
    }

    .small {
      font-size: 0.85rem;
    }

    .note {
      text-align: center;
    }
  `,
})
export class WaitingRoomPage {
  readonly id = input.required<string>();

  private readonly api = inject(WaitingRoomApi);
  private readonly passes = inject(QueuePassMemory);
  private readonly router = inject(Router);
  private readonly destroyRef = inject(DestroyRef);

  protected readonly event = inject(EventApi).details(this.id);
  protected readonly place = signal<Place | null>(null);
  /** The furthest place seen here, to show how far the line moved since. */
  protected readonly firstPosition = signal(0);
  protected readonly checkedAt = signal<Date | null>(null);
  protected readonly problem = signal<ApiProblem | null>(null);
  protected readonly closed = signal(false);

  protected readonly ahead = computed(() => Math.max(0, (this.place()?.position ?? 1) - 1));
  protected readonly moved = computed(() => {
    const place = this.place();
    return place ? Math.max(0, this.firstPosition() - place.position) : 0;
  });
  protected readonly waitText = computed(() =>
    describeWait(this.place()?.estimatedWaitSeconds ?? 0),
  );

  private timer: ReturnType<typeof setTimeout> | undefined;

  constructor() {
    const title = inject(Title);
    this.destroyRef.onDestroy(() => clearTimeout(this.timer));
    effect(() => {
      const eventId = this.id();
      untracked(() => this.enter(eventId));
    });
    effect(() => {
      if (this.event.hasValue()) {
        title.setTitle(`Fila: ${this.event.value().title} | Esgotado`);
      }
    });
  }

  private enter(eventId: string): void {
    clearTimeout(this.timer);
    this.place.set(null);
    this.firstPosition.set(0);
    this.problem.set(null);
    this.closed.set(false);
    this.join(eventId);
  }

  private join(eventId: string): void {
    this.api
      .join(eventId)
      .pipe(takeUntilDestroyed(this.destroyRef))
      .subscribe({
        next: (status) => this.arrived(eventId, status),
        error: (error: unknown) => this.failed(ApiProblem.from(error), () => this.join(eventId)),
      });
  }

  private check(eventId: string): void {
    this.api
      .status(eventId)
      .pipe(takeUntilDestroyed(this.destroyRef))
      .subscribe({
        next: (status) => this.arrived(eventId, status),
        error: (error: unknown) => {
          const problem = ApiProblem.from(error);
          // Out of the line, as after a pass that ran out unused: back in, at the end
          if (problem.status === 404) {
            this.join(eventId);
          } else {
            this.failed(problem, () => this.check(eventId));
          }
        },
      });
  }

  private arrived(eventId: string, status: WaitingRoomStatus): void {
    this.problem.set(null);
    this.checkedAt.set(new Date());
    if (status.state === 'ADMITTED' && status.pass && status.passExpiresAt) {
      this.passes.remember(eventId, { pass: status.pass, expiresAt: status.passExpiresAt });
      void this.router.navigate(['/eventos', eventId], { replaceUrl: true });
      return;
    }
    const position = status.position ?? 1;
    this.place.set({ position, estimatedWaitSeconds: status.estimatedWaitSeconds ?? 0 });
    this.firstPosition.update((first) => Math.max(first, position));
    this.later(() => this.check(eventId), (status.retryAfterSeconds ?? 5) * 1000);
  }

  /** A closed room stops the page; anything else may pass, and the place stays while the page asks again. */
  private failed(problem: ApiProblem, retry: () => void): void {
    this.problem.set(problem);
    if (FINAL_STATUSES.includes(problem.status)) {
      this.closed.set(true);
      return;
    }
    this.later(retry, RETRY_MS);
  }

  private later(next: () => void, delayMs: number): void {
    clearTimeout(this.timer);
    this.timer = setTimeout(next, delayMs);
  }
}

/** The line moves in batches, so the wait is a rough figure: "menos de 1 minuto", "cerca de 4 minutos". */
function describeWait(seconds: number): string {
  if (seconds < 60) {
    return 'menos de 1 minuto';
  }
  const minutes = Math.round(seconds / 60);
  if (minutes < 60) {
    return `cerca de ${minutes} ${minutes === 1 ? 'minuto' : 'minutos'}`;
  }
  const hours = Math.floor(minutes / 60);
  return `mais de ${hours} ${hours === 1 ? 'hora' : 'horas'}`;
}
