import { CurrencyPipe, DatePipe } from '@angular/common';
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
import { firstValueFrom } from 'rxjs';
import { AuthService } from '../../../core/auth/auth.service';
import { Countdown } from '../../../core/components/countdown';
import { ProblemAlert } from '../../../core/components/problem-alert';
import { ApiProblem } from '../../../core/models/api-problem';
import { categoryLabel } from '../../../core/models/event-category';
import { PluralPipe } from '../../../core/pipes/plural.pipe';
import { SeatLegend } from '../components/seat-legend';
import { SeatPicker } from '../components/seat-picker';
import { ActiveHold } from '../models/active-hold';
import { SeatMap, SeatPick } from '../models/seat-map';
import { QueuePass } from '../models/waiting-room';
import { EventApi } from '../services/event-api';
import { Connection, LiveSeatMap } from '../services/live-seat-map';
import { QueuePassMemory } from '../services/queue-pass-memory';
import { SelectionMemory } from '../services/selection-memory';

const CONNECTION_LABELS: Readonly<Record<Connection, string>> = {
  connecting: 'Conectando…',
  live: 'Ao vivo',
  reconnecting: 'Reconectando…',
};

/**
 * The event and its live seat map, where the customer picks seats and holds them (RF05, RF07, RF08, RF09). An event
 * with a waiting room lets only who has the pass of the line choose (RF26).
 */
@Component({
  selector: 'app-event-page',
  imports: [
    CurrencyPipe,
    DatePipe,
    RouterLink,
    Countdown,
    ProblemAlert,
    PluralPipe,
    SeatLegend,
    SeatPicker,
  ],
  providers: [LiveSeatMap],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    @if (event.error(); as error) {
      <section class="page">
        <app-problem-alert [problem]="problemOf(error)" />
        <div class="actions">
          <a class="button" routerLink="/">Voltar para a vitrine</a>
        </div>
      </section>
    } @else if (event.hasValue()) {
      @let detail = event.value();
      <article class="page">
        <header class="page-header">
          <div class="actions">
            <span class="badge badge--info">{{ categoryLabel(detail.category) }}</span>
            @if (detail.waitingRoomEnabled) {
              <span class="badge badge--warning">Fila virtual</span>
            }
          </div>
          <h1>{{ detail.title }}</h1>
          <p class="when">
            <time [attr.datetime]="detail.startsAt">{{
              detail.startsAt | date: "EEEE, d 'de' MMMM 'de' y 'às' HH:mm"
            }}</time>
          </p>
          <p class="muted">{{ detail.venueName }} · {{ detail.address }} · {{ detail.city }}</p>
          @if (detail.description) {
            <p class="description">{{ detail.description }}</p>
          }
        </header>

        <div class="layout">
          <section class="map card" aria-labelledby="map-title">
            <div class="map-head">
              <h2 id="map-title">Escolha seus assentos</h2>
              <span
                class="connection"
                [class.connection--live]="live.connection() === 'live'"
                role="status"
              >
                {{ connectionLabels[live.connection()] }}
              </span>
            </div>
            @if (needsQueue()) {
              <div class="alert alert--info">
                <p>
                  Este evento tem fila virtual. Entre na sala de espera e, quando chegar sua vez,
                  escolha seus assentos.
                </p>
                <div class="actions">
                  <a
                    class="button button--primary button--small"
                    [routerLink]="['/eventos', id(), 'fila']"
                  >
                    Entrar na fila
                  </a>
                </div>
              </div>
            } @else if (passOfTheLine(); as pass) {
              <div class="alert alert--success">
                <p>
                  Sua vez chegou! Você tem
                  <app-countdown [until]="pass.expiresAt" (expired)="passEnded()" /> para escolher e
                  reservar.
                </p>
              </div>
            }
            @if (myHold(); as hold) {
              <div class="alert alert--info">
                <p>
                  Você está segurando {{ hold.seats.length | plural: 'assento' : 'assentos' }} por
                  mais <app-countdown [until]="hold.expiresAt" (expired)="holdEnded()" />.
                </p>
                <div class="actions">
                  <a
                    class="button button--primary button--small"
                    [routerLink]="['/checkout', hold.holdId]"
                  >
                    Ir para o pagamento
                  </a>
                </div>
              </div>
            }
            @if (live.problem(); as problem) {
              <app-problem-alert [problem]="problem">
                <div class="actions">
                  <button type="button" class="button button--small" (click)="live.reload(id())">
                    Tentar de novo
                  </button>
                </div>
              </app-problem-alert>
            }
            @if (live.map(); as map) {
              <app-seat-legend />
              <app-seat-picker
                [sectors]="map.sectors"
                [chosen]="chosenIds()"
                [mine]="mineIds()"
                (picked)="toggle($event)"
              />
            } @else if (!live.problem()) {
              <p class="loading">Carregando o mapa…</p>
            }
          </section>

          <aside class="selection card" aria-labelledby="selection-title">
            <h2 id="selection-title">Sua escolha</h2>
            @if (notice(); as notice) {
              <p class="alert alert--warning" role="status">{{ notice }}</p>
            }
            @if (needsQueue()) {
              <app-problem-alert [problem]="problem()" />
              <p class="muted">
                Quando chegar sua vez na fila, é aqui que você escolhe os assentos.
              </p>
            } @else if (picks().length === 0) {
              <p class="muted">
                Toque nos assentos livres do mapa: até
                {{ limit() | plural: 'assento' : 'assentos' }} por pedido.
              </p>
            } @else {
              <ul class="picks">
                @for (pick of picks(); track pick.seatId) {
                  <li>
                    <span
                      >{{ pick.sectorName }} · fileira {{ pick.row }}, assento
                      {{ pick.number }}</span
                    >
                    <span class="price">{{ pick.price | currency }}</span>
                    <button
                      type="button"
                      class="button button--ghost button--small"
                      (click)="toggle(pick)"
                      [attr.aria-label]="
                        'Tirar ' +
                        pick.sectorName +
                        ' fileira ' +
                        pick.row +
                        ' assento ' +
                        pick.number
                      "
                    >
                      Tirar
                    </button>
                  </li>
                }
              </ul>
              <p class="total">
                <span>Total</span> <strong>{{ total() | currency }}</strong>
              </p>
              <p class="muted small">A taxa de serviço e a meia-entrada entram no pagamento.</p>
              <app-problem-alert [problem]="problem()">
                @if (activeHoldId(); as holdId) {
                  <div class="actions">
                    <a class="button button--small" [routerLink]="['/checkout', holdId]"
                      >Continuar a reserva</a
                    >
                  </div>
                }
              </app-problem-alert>
              <button
                type="button"
                class="button button--primary"
                [disabled]="holding()"
                (click)="reserve()"
              >
                {{
                  holding()
                    ? 'Reservando…'
                    : 'Reservar ' + (picks().length | plural: 'assento' : 'assentos')
                }}
              </button>
            }
          </aside>
        </div>
      </article>
    } @else {
      <p class="loading">Carregando o evento…</p>
    }
  `,
  styles: `
    .description {
      max-width: 60ch;
      white-space: pre-line;
    }

    .layout {
      display: grid;
      grid-template-columns: minmax(0, 2fr) minmax(16rem, 1fr);
      gap: 1rem;
      align-items: start;
    }

    @media (max-width: 52rem) {
      .layout {
        grid-template-columns: minmax(0, 1fr);
      }
    }

    .map-head {
      display: flex;
      flex-wrap: wrap;
      justify-content: space-between;
      align-items: baseline;
      gap: 0.5rem;
    }

    .connection {
      color: var(--color-muted);
      font-size: 0.85rem;
    }

    .connection--live {
      color: var(--color-success);
    }

    .connection--live::before {
      content: '● ';
    }

    .selection {
      position: sticky;
      top: 1rem;
    }

    .picks {
      display: grid;
      gap: 0.4rem;
      margin: 0;
      padding: 0;
      list-style: none;
    }

    .picks li {
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      gap: 0.25rem 0.75rem;
    }

    .picks .price {
      margin-left: auto;
      font-variant-numeric: tabular-nums;
    }

    .total {
      display: flex;
      justify-content: space-between;
      font-size: 1.15rem;
    }

    .small {
      font-size: 0.85rem;
    }
  `,
})
export class EventPage {
  readonly id = input.required<string>();

  private readonly api = inject(EventApi);
  private readonly auth = inject(AuthService);
  private readonly router = inject(Router);
  private readonly memory = inject(SelectionMemory);
  private readonly passes = inject(QueuePassMemory);
  private readonly destroyRef = inject(DestroyRef);
  protected readonly live = inject(LiveSeatMap);

  protected readonly event = this.api.details(this.id);
  protected readonly picks = signal<readonly SeatPick[]>([]);
  protected readonly myHold = signal<ActiveHold | null>(null);
  protected readonly notice = signal<string | null>(null);
  protected readonly problem = signal<ApiProblem | null>(null);
  protected readonly holding = signal(false);
  protected readonly queuePass = signal<QueuePass | null>(null);

  protected readonly connectionLabels = CONNECTION_LABELS;
  protected readonly categoryLabel = categoryLabel;
  protected readonly chosenIds = computed(() => new Set(this.picks().map((pick) => pick.seatId)));
  protected readonly mineIds = computed(
    () => new Set(this.myHold()?.seats.map((seat) => seat.seatId) ?? []),
  );
  protected readonly limit = computed(() => this.live.map()?.maxSeatsPerOrder ?? 1);
  protected readonly total = computed(() =>
    this.picks().reduce((sum, pick) => sum + pick.price, 0),
  );
  protected readonly waitingRoom = computed(
    () => this.event.hasValue() && this.event.value().waitingRoomEnabled,
  );
  /** The pass counts only where there is a line. */
  protected readonly passOfTheLine = computed(() => (this.waitingRoom() ? this.queuePass() : null));
  protected readonly needsQueue = computed(() => this.waitingRoom() && this.queuePass() === null);
  protected readonly activeHoldId = computed(() => {
    const problem = this.problem();
    const holdId = problem?.is('active-hold') ? problem.properties['holdId'] : null;
    return typeof holdId === 'string' ? holdId : null;
  });

  /** A new choice is a new request; the same choice sent again keeps its key (RF09). */
  private idempotencyKey = crypto.randomUUID();

  constructor() {
    const title = inject(Title);
    effect(() => {
      const eventId = this.id();
      untracked(() => this.open(eventId));
    });
    effect(() => {
      const map = this.live.map();
      if (map) {
        untracked(() => this.dropTaken(map));
      }
    });
    effect(() => {
      if (this.event.hasValue()) {
        title.setTitle(`${this.event.value().title} | Esgotado`);
      }
    });
  }

  protected toggle(pick: SeatPick): void {
    this.notice.set(null);
    const picks = this.picks();
    if (this.needsQueue()) {
      this.notice.set('Este evento tem fila virtual: entre na fila para escolher os assentos.');
    } else if (picks.some((chosen) => chosen.seatId === pick.seatId)) {
      this.setPicks(picks.filter((chosen) => chosen.seatId !== pick.seatId));
    } else if (this.myHold()) {
      this.notice.set(
        'Você já está segurando assentos neste evento. Termine o pagamento ou solte a reserva para escolher outros.',
      );
    } else if (picks.length >= this.limit()) {
      const limit = this.limit();
      this.notice.set(
        `Neste evento dá para escolher até ${limit} ${limit === 1 ? 'assento' : 'assentos'} por pedido.`,
      );
    } else {
      this.setPicks([...picks, pick]);
    }
  }

  protected async reserve(): Promise<void> {
    const eventId = this.id();
    const picks = this.picks();
    if (picks.length === 0 || this.holding()) {
      return;
    }
    if (!this.auth.loggedIn()) {
      this.memory.rememberPicks(eventId, picks);
      await this.auth.login(this.router.url);
      return;
    }
    this.holding.set(true);
    this.problem.set(null);
    try {
      const seatIds = picks.map((pick) => pick.seatId);
      const pass = this.passOfTheLine()?.pass;
      const hold = await firstValueFrom(this.api.hold(eventId, seatIds, this.idempotencyKey, pass));
      this.memory.rememberHold(eventId, hold.holdId);
      await this.router.navigate(['/checkout', hold.holdId]);
    } catch (error) {
      const problem = ApiProblem.from(error);
      if (problem.is('queue-pass')) {
        // Back to the line: the pass ran out or is not this customer's
        this.dropPass();
      }
      this.problem.set(problem);
    } finally {
      this.holding.set(false);
    }
  }

  protected passEnded(): void {
    this.dropPass();
    this.notice.set('Seu passe da fila venceu. Entre na fila de novo para escolher os assentos.');
  }

  protected holdEnded(): void {
    this.myHold.set(null);
    this.memory.forgetHold(this.id());
  }

  protected problemOf(error: unknown): ApiProblem {
    return ApiProblem.from(error);
  }

  private open(eventId: string): void {
    this.myHold.set(null);
    this.problem.set(null);
    this.notice.set(null);
    this.picks.set(this.memory.takePicks(eventId));
    this.queuePass.set(this.passes.passOf(eventId));
    this.live.watch(eventId);
    this.findMyHold(eventId);
  }

  /** The hold made here before, still on, makes its seats "meu" and offers the way to pay. */
  private findMyHold(eventId: string): void {
    const holdId = this.memory.holdOf(eventId);
    if (!holdId || !this.auth.loggedIn()) {
      return;
    }
    this.api
      .findHold(holdId)
      .pipe(takeUntilDestroyed(this.destroyRef))
      .subscribe({
        next: (hold) => {
          if (hold.status === 'ACTIVE' && Date.parse(hold.expiresAt) > Date.now()) {
            this.myHold.set(hold);
          } else {
            this.memory.forgetHold(eventId);
          }
        },
        error: () => this.memory.forgetHold(eventId),
      });
  }

  /** A chosen seat that someone else held or bought leaves the selection, with a word about it. */
  private dropTaken(map: SeatMap): void {
    const statusById = new Map(
      map.sectors.flatMap((sector) =>
        sector.seats.map((seat) => [seat.seatId, seat.status] as const),
      ),
    );
    const taken = this.picks().filter((pick) => statusById.get(pick.seatId) !== 'AVAILABLE');
    if (taken.length === 0) {
      return;
    }
    this.setPicks(this.picks().filter((pick) => !taken.includes(pick)));
    const [first] = taken;
    this.notice.set(
      taken.length === 1
        ? `Alguém acabou de reservar ${first.sectorName}, fileira ${first.row}, assento ${first.number}. Escolha outro.`
        : `Alguém acabou de reservar ${taken.length} dos assentos que você escolheu. Escolha outros.`,
    );
  }

  private dropPass(): void {
    this.passes.forget(this.id());
    this.queuePass.set(null);
    this.setPicks([]);
  }

  private setPicks(picks: readonly SeatPick[]): void {
    this.picks.set(picks);
    this.problem.set(null);
    this.idempotencyKey = crypto.randomUUID();
  }
}
