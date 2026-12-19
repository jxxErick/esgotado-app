import { CurrencyPipe, DatePipe } from '@angular/common';
import {
  ChangeDetectionStrategy,
  Component,
  computed,
  effect,
  inject,
  input,
  linkedSignal,
  signal,
  viewChild,
} from '@angular/core';
import { Title } from '@angular/platform-browser';
import { RouterLink } from '@angular/router';
import { auditTime, filter, firstValueFrom } from 'rxjs';
import { ProblemAlert } from '../../../core/components/problem-alert';
import { ApiProblem } from '../../../core/models/api-problem';
import { categoryLabel } from '../../../core/models/event-category';
import { LiveSeats } from '../../../core/services/live-seats';
import { CouponPanel } from '../components/coupon-panel';
import { PriceForm } from '../components/price-form';
import { SalesPanel } from '../components/sales-panel';
import { OrganizerEvent, PriceChange } from '../models/organizer';
import { SalesReport } from '../models/sales-report';
import { OrganizerApi } from '../services/organizer-api';

/**
 * One event of the organizer: prices and publishing while it is a draft, the live sales panel once it is on sale
 * (RF27). The panel asks again whenever the seat stream reports a change, at most twice a second.
 */
@Component({
  selector: 'app-organizer-event-page',
  imports: [CurrencyPipe, DatePipe, RouterLink, ProblemAlert, PriceForm, SalesPanel, CouponPanel],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    @if (events.error(); as error) {
      <section class="page">
        <app-problem-alert [problem]="problemOf(error)" />
      </section>
    } @else if (events.hasValue()) {
      @if (event(); as current) {
        <article class="page">
          <header class="page-header">
            <a class="back" routerLink="/organizador">Meus eventos</a>
            <h1>{{ current.title }}</h1>
            <p class="actions">
              @if (current.status === 'PUBLISHED') {
                <span class="badge badge--success">À venda</span>
              } @else {
                <span class="badge badge--muted">Rascunho</span>
              }
              <span class="badge badge--info">{{ categoryLabel(current.category) }}</span>
              @if (current.waitingRoom.enabled) {
                <span class="badge badge--warning">
                  Fila virtual: {{ current.waitingRoom.batchSize }} a cada
                  {{ current.waitingRoom.intervalSeconds }} s
                </span>
              }
            </p>
            <p class="muted when">
              {{ current.startsAt | date: "EEEE, d 'de' MMMM 'de' y 'às' HH:mm" }} ·
              {{ current.venueName }} · {{ current.city }} · até
              {{ current.maxSeatsPerOrder }} assentos por pedido
            </p>
          </header>

          @if (notice(); as notice) {
            <p class="alert alert--success" role="status">{{ notice }}</p>
          }
          <app-problem-alert [problem]="problem()" />

          @if (current.status === 'DRAFT') {
            <app-price-form
              [prices]="current.prices"
              [busy]="busy() !== null"
              (saved)="savePrices($event)"
            />

            <section class="card" aria-labelledby="publish-title">
              <h2 id="publish-title">Publicar</h2>
              @if (!confirming()) {
                <p class="muted">
                  @if (allPriced()) {
                    Tudo pronto. Ao publicar, o evento aparece na vitrine e as vendas abrem.
                  } @else {
                    Salve o preço de todos os setores para poder publicar.
                  }
                </p>
                <div class="actions">
                  <button
                    type="button"
                    class="button button--primary"
                    [disabled]="!allPriced() || busy() !== null"
                    (click)="confirming.set(true)"
                  >
                    Publicar evento
                  </button>
                </div>
              } @else {
                <div class="alert alert--warning" role="alert">
                  <strong>Publicar agora?</strong>
                  <p>As vendas abrem na hora e os preços não mudam mais depois disso.</p>
                  <div class="actions">
                    <button
                      type="button"
                      class="button button--primary"
                      [disabled]="busy() !== null"
                      (click)="publish()"
                    >
                      {{ busy() === 'publish' ? 'Publicando…' : 'Publicar' }}
                    </button>
                    <button
                      type="button"
                      class="button button--ghost"
                      [disabled]="busy() !== null"
                      (click)="confirming.set(false)"
                    >
                      Voltar
                    </button>
                  </div>
                </div>
              }
            </section>
          } @else {
            <p class="actions">
              <a class="button button--small" [routerLink]="['/eventos', current.id]"
                >Ver a página pública</a
              >
              <span class="muted">
                Preços:
                @for (price of current.prices; track price.sectorId; let last = $last) {
                  {{ price.sectorName }} {{ price.price | currency }}{{ last ? '' : ' ·' }}
                }
              </span>
            </p>
            @if (report(); as report) {
              @if (sales.error()) {
                <p class="alert alert--warning" role="status">
                  Não deu para atualizar o painel agora. Tentando de novo…
                </p>
              }
              <app-sales-panel [report]="report" />
              <app-coupon-panel [eventId]="current.id" />
            } @else if (salesProblem(); as problem) {
              @if (problem.status === 404) {
                <p class="card loading" role="status">
                  Abrindo as vendas… o painel aparece em instantes.
                </p>
              } @else {
                <app-problem-alert [problem]="problem">
                  <p>Tentando de novo em instantes.</p>
                </app-problem-alert>
              }
            } @else {
              <p class="loading">Carregando o painel de vendas…</p>
            }
          }
        </article>
      } @else {
        <section class="page">
          <div class="alert alert--error" role="alert">
            <strong>Evento não encontrado</strong>
            <p>Esse evento não existe ou é de outro organizador.</p>
          </div>
          <div class="actions"><a class="button" routerLink="/organizador">Meus eventos</a></div>
        </section>
      }
    } @else {
      <p class="loading">Carregando o evento…</p>
    }
  `,
})
export class OrganizerEventPage {
  readonly id = input.required<string>();

  private readonly api = inject(OrganizerApi);
  private readonly liveSeats = inject(LiveSeats);
  private readonly couponPanel = viewChild(CouponPanel);

  protected readonly events = this.api.events();
  protected readonly event = computed(
    () =>
      (this.events.hasValue()
        ? this.events.value().find((event) => event.id === this.id())
        : undefined) ?? null,
  );
  protected readonly onSale = computed(() => {
    const event = this.event();
    return event?.status === 'PUBLISHED' ? event.id : null;
  });
  protected readonly sales = this.api.salesReport(this.onSale);
  /** The last report that arrived stays on screen while a new one loads or fails. */
  protected readonly report = linkedSignal<SalesReport | undefined, SalesReport | null>({
    source: () => (this.sales.hasValue() ? this.sales.value() : undefined),
    computation: (current, previous) =>
      current ?? (previous?.value?.eventId === this.onSale() ? previous.value : null),
  });
  protected readonly salesProblem = computed(() => {
    const error = this.sales.error();
    return error ? ApiProblem.from(error) : null;
  });
  protected readonly allPriced = computed(
    () => this.event()?.prices.every((price) => price.price !== null) ?? false,
  );
  protected readonly busy = signal<'prices' | 'publish' | null>(null);
  protected readonly confirming = signal(false);
  protected readonly notice = signal<string | null>(null);
  protected readonly problem = signal<ApiProblem | null>(null);
  protected readonly categoryLabel = categoryLabel;

  constructor() {
    const title = inject(Title);
    effect(() => {
      const event = this.event();
      if (event) {
        title.setTitle(`${event.title} | Organizador | Esgotado`);
      }
    });
    // Every change of a seat may be a sale, and a sale or an expired order moves the coupons' uses: ask again, at
    // most twice a second
    effect((onCleanup) => {
      const eventId = this.onSale();
      if (!eventId) {
        return;
      }
      let opened = 0;
      const subscription = this.liveSeats
        .watch(eventId)
        .pipe(
          filter((event) => event.kind === 'changed' || (event.kind === 'opened' && opened++ > 0)),
          auditTime(500),
        )
        .subscribe(() => {
          this.sales.reload();
          this.couponPanel()?.reload();
        });
      onCleanup(() => subscription.unsubscribe());
    });
    // Right after publishing the booking may not know the sale yet (404): it shows up in a moment
    effect((onCleanup) => {
      const problem = this.salesProblem();
      if (!problem) {
        return;
      }
      const timer = setTimeout(() => this.sales.reload(), problem.status === 404 ? 2000 : 5000);
      onCleanup(() => clearTimeout(timer));
    });
  }

  protected async savePrices(prices: PriceChange[]): Promise<void> {
    await this.change('prices', 'Preços salvos.', () => this.api.setPrices(this.id(), prices));
  }

  protected async publish(): Promise<void> {
    await this.change('publish', 'Evento publicado! As vendas estão abertas.', () =>
      this.api.publish(this.id()),
    );
    this.confirming.set(false);
  }

  protected problemOf(error: unknown): ApiProblem {
    return ApiProblem.from(error);
  }

  private async change(
    kind: 'prices' | 'publish',
    done: string,
    request: () => ReturnType<OrganizerApi['publish']>,
  ): Promise<void> {
    if (this.busy()) {
      return;
    }
    this.busy.set(kind);
    this.problem.set(null);
    this.notice.set(null);
    try {
      const updated: OrganizerEvent = await firstValueFrom(request());
      this.events.update((events) =>
        events?.map((event) => (event.id === updated.id ? updated : event)),
      );
      this.notice.set(done);
    } catch (error) {
      this.problem.set(ApiProblem.from(error));
    } finally {
      this.busy.set(null);
    }
  }
}
