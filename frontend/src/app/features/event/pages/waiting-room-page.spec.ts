import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { Component } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { Router, provideRouter, withComponentInputBinding } from '@angular/router';
import { RouterTestingHarness } from '@angular/router/testing';
import { textOf } from '../../../../testing/dom';
import { PT_BR } from '../../../../testing/locale';
import { EventDetail } from '../models/event-detail';
import { WaitingRoomStatus } from '../models/waiting-room';
import { WaitingRoomPage } from './waiting-room-page';

@Component({ selector: 'app-event-stub', template: 'mapa' })
class EventStub {}

const JOIN_URL = '/api/booking/waiting-room/e-1/join';
const STATUS_URL = '/api/booking/waiting-room/e-1';

const DETAIL: EventDetail = {
  id: 'e-1',
  title: 'Noite do Rock',
  description: null,
  category: 'SHOW',
  startsAt: '2027-03-20T23:00:00Z',
  venueName: 'Arena Recife',
  city: 'Recife',
  address: 'Av. Central, 100',
  maxSeatsPerOrder: 2,
  waitingRoomEnabled: true,
  sectors: [{ id: 'sec-1', name: 'Pista', rowCount: 2, seatsPerRow: 2, price: 180 }],
};

function waiting(
  position: number,
  estimatedWaitSeconds: number,
  retryAfterSeconds = 5,
): WaitingRoomStatus {
  return {
    eventId: 'e-1',
    state: 'WAITING',
    position,
    estimatedWaitSeconds,
    retryAfterSeconds,
    pass: null,
    passExpiresAt: null,
  };
}

describe('WaitingRoomPage', () => {
  let backend: HttpTestingController;

  afterEach(() => vi.useRealTimers());

  async function open(): Promise<RouterTestingHarness> {
    sessionStorage.clear();
    TestBed.configureTestingModule({
      providers: [
        provideRouter(
          [
            { path: 'eventos/:id/fila', component: WaitingRoomPage },
            { path: 'eventos/:id', component: EventStub },
          ],
          withComponentInputBinding(),
        ),
        provideHttpClient(),
        provideHttpClientTesting(),
        ...PT_BR,
      ],
    });
    backend = TestBed.inject(HttpTestingController);
    const harness = await RouterTestingHarness.create('/eventos/e-1/fila');
    // The page asks again on its own clock: from here on the test moves it
    vi.useFakeTimers();
    backend.expectOne('/api/catalog/events/e-1').flush(DETAIL);
    return harness;
  }

  /** Lets the answers land and the page render. */
  async function settle(): Promise<void> {
    await vi.advanceTimersByTimeAsync(0);
    TestBed.tick();
  }

  it('joins the line and shows the place moving batch by batch', async () => {
    const harness = await open();
    backend.expectOne(JOIN_URL).flush(waiting(12, 75));
    await settle();

    let text = textOf(harness.routeNativeElement);
    expect(text).toContain('Noite do Rock');
    expect(text).toContain('Você é o 12º da fila');
    expect(text).toContain('Na sua frente 11 pessoas');
    expect(text).toContain('Tempo estimado cerca de 1 minuto');

    // The answer said when the next batch goes: not a moment before
    await vi.advanceTimersByTimeAsync(4999);
    backend.expectNone(STATUS_URL);
    await vi.advanceTimersByTimeAsync(1);
    backend.expectOne(STATUS_URL).flush(waiting(2, 15));
    await settle();

    text = textOf(harness.routeNativeElement);
    expect(text).toContain('Você é o 2º da fila');
    expect(text).toContain('Na sua frente 1 pessoa');
    expect(text).toContain('Você já andou 10 posições desde que entrou');
  });

  it('takes the pass to the seat map once the turn comes', async () => {
    await open();
    backend.expectOne(JOIN_URL).flush(waiting(1, 1, 1));
    await settle();

    await vi.advanceTimersByTimeAsync(1000);
    backend.expectOne(STATUS_URL).flush({
      eventId: 'e-1',
      state: 'ADMITTED',
      position: null,
      estimatedWaitSeconds: null,
      retryAfterSeconds: null,
      pass: 'pass-from-the-line',
      passExpiresAt: '2099-01-01T00:00:00Z',
    } satisfies WaitingRoomStatus);
    await settle();

    expect(TestBed.inject(Router).url).toBe('/eventos/e-1');
    expect(JSON.parse(sessionStorage.getItem('soldout.queue-pass.e-1') ?? 'null')).toEqual({
      pass: 'pass-from-the-line',
      expiresAt: '2099-01-01T00:00:00Z',
    });
  });

  it('joins again when the line no longer knows the customer', async () => {
    const harness = await open();
    backend.expectOne(JOIN_URL).flush(waiting(3, 20));
    await settle();

    await vi.advanceTimersByTimeAsync(5000);
    backend.expectOne(STATUS_URL).flush(
      {
        type: 'urn:soldout:problem:not-found',
        title: 'Não encontrado',
        status: 404,
        detail: 'Você não está na fila deste evento.',
      },
      { status: 404, statusText: 'Not Found' },
    );
    backend.expectOne(JOIN_URL).flush(waiting(8, 40));
    await settle();

    expect(textOf(harness.routeNativeElement)).toContain('Você é o 8º da fila');
  });

  it('keeps the place through a lost answer and asks again', async () => {
    const harness = await open();
    backend.expectOne(JOIN_URL).flush(waiting(4, 30));
    await settle();

    await vi.advanceTimersByTimeAsync(5000);
    backend.expectOne(STATUS_URL).error(new ProgressEvent('error'));
    await settle();
    let text = textOf(harness.routeNativeElement);
    expect(text).toContain('Você é o 4º da fila');
    expect(text).toContain('Seu lugar continua guardado');

    await vi.advanceTimersByTimeAsync(5000);
    backend.expectOne(STATUS_URL).flush(waiting(2, 10));
    await settle();
    text = textOf(harness.routeNativeElement);
    expect(text).toContain('Você é o 2º da fila');
    expect(text).not.toContain('Seu lugar continua guardado');
  });

  it('says why an event has no line and stops asking', async () => {
    const harness = await open();
    backend.expectOne(JOIN_URL).flush(
      {
        type: 'urn:soldout:problem:business-rule',
        title: 'Não foi possível concluir',
        status: 422,
        detail: 'Este evento não tem fila: é só escolher os assentos no mapa.',
      },
      { status: 422, statusText: 'Unprocessable Entity' },
    );
    await settle();

    expect(textOf(harness.routeNativeElement)).toContain('Este evento não tem fila');
    const back = harness.routeNativeElement?.querySelector('a[href="/eventos/e-1"]');
    expect(textOf(back)).toBe('Voltar para o evento');
    await vi.advanceTimersByTimeAsync(60_000);
    backend.expectNone(JOIN_URL);
    backend.expectNone(STATUS_URL);
  });
});
