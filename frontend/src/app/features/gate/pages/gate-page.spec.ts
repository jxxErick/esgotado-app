import { formatDate } from '@angular/common';
import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { RouterTestingHarness } from '@angular/router/testing';
import { button, textOf, type } from '../../../../testing/dom';
import { PT_BR } from '../../../../testing/locale';
import { CameraProblem } from '../models/camera-problem';
import { CheckIn, GateEvent, GateSetup } from '../models/check-in';
import { QrCamera } from '../services/qr-camera';
import { GatePage } from './gate-page';

const EVENTS_URL = '/api/booking/check-ins/events';
const CHECK_IN_URL = '/api/booking/check-ins';
const SETUP_KEY = 'soldout.gate-setup';
const SETUP: GateSetup = { eventId: 'e-1', gate: 'Portão Norte' };

const EVENTS: GateEvent[] = [
  {
    eventId: 'e-1',
    title: 'Noite do Rock',
    venueName: 'Arena Recife',
    city: 'Recife',
    startsAt: '2027-03-20T23:00:00Z',
  },
  {
    eventId: 'e-2',
    title: 'Sarau de Domingo',
    venueName: 'Teatro Santa Isabel',
    city: 'Recife',
    startsAt: '2027-03-21T19:00:00Z',
  },
];

function answer(fields: Partial<CheckIn>): CheckIn {
  return {
    result: 'VALID',
    reason: null,
    ticketId: 't-1',
    eventId: 'e-1',
    eventTitle: 'Noite do Rock',
    startsAt: '2027-03-20T23:00:00Z',
    sectorName: 'Pista',
    row: 'A',
    number: 7,
    ticketType: 'FULL',
    checkedInAt: '2027-03-20T15:05:00Z',
    checkedInGate: 'Portão Norte',
    ...fields,
  };
}

/** The camera, without a camera: the test puts a QR in front of it. */
class FakeQrCamera {
  refusal: CameraProblem | null = null;
  private found: ((text: string) => void) | null = null;

  async start(_video: HTMLVideoElement, found: (text: string) => void): Promise<void> {
    if (this.refusal) {
      throw this.refusal;
    }
    this.found = found;
  }

  stop(): void {
    this.found = null;
  }

  /** A QR in front of the camera for one frame. */
  show(text: string): void {
    this.found?.(text);
  }
}

describe('GatePage', () => {
  let backend: HttpTestingController;
  let camera: FakeQrCamera;

  afterEach(() => vi.useRealTimers());

  async function open(setup: GateSetup | null = SETUP): Promise<HTMLElement> {
    localStorage.clear();
    if (setup) {
      localStorage.setItem(SETUP_KEY, JSON.stringify(setup));
    }
    camera = new FakeQrCamera();
    TestBed.configureTestingModule({
      providers: [
        provideRouter([{ path: 'portaria', component: GatePage }]),
        provideHttpClient(),
        provideHttpClientTesting(),
        { provide: QrCamera, useValue: camera },
        ...PT_BR,
      ],
    });
    backend = TestBed.inject(HttpTestingController);
    const harness = await RouterTestingHarness.create('/portaria');
    // The pause between reads of the same QR runs on the clock: from here on the test moves it
    vi.useFakeTimers({ now: new Date('2027-03-20T15:10:00Z') });
    backend.expectOne(EVENTS_URL).flush(EVENTS);
    await settle();
    return harness.routeNativeElement as HTMLElement;
  }

  /** Lets the answers land and the page render. */
  async function settle(): Promise<void> {
    await vi.advanceTimersByTimeAsync(0);
    TestBed.tick();
  }

  async function cameraOn(root: HTMLElement): Promise<void> {
    button(root, 'Ligar a câmera').click();
    await settle();
  }

  function expectRead(code: string) {
    const read = backend.expectOne({ method: 'POST', url: CHECK_IN_URL });
    expect(read.request.body).toEqual({ eventId: 'e-1', gate: 'Portão Norte', code });
    return read;
  }

  it('asks for the show and the gate once, and the phone remembers both', async () => {
    const root = await open(null);
    expect(textOf(root)).toContain('Conferir ingressos');

    type(root.querySelector('#gate-event'), 'e-1');
    type(root.querySelector('#gate-name'), '  Portão Norte ');
    button(root, 'Começar a conferir').click();
    await settle();

    const text = textOf(root);
    expect(text).toContain('Noite do Rock');
    expect(text).toContain('Portão: Portão Norte');
    expect(text).toContain('Aponte a câmera para o QR do ingresso.');
    expect(JSON.parse(localStorage.getItem(SETUP_KEY) ?? 'null')).toEqual(SETUP);
  });

  it('lets a valid ticket in, asks for the document of a meia, and reads a QR held still only once', async () => {
    const root = await open();
    await cameraOn(root);

    camera.show('qr-1');
    expectRead('qr-1').flush(answer({ ticketType: 'HALF' }));
    await settle();

    let text = textOf(root);
    expect(text).toContain('Válido');
    expect(text).toContain('Pista · Fileira A · Assento 7');
    expect(text).toContain('Meia-entrada: confira o documento.');

    // The person keeps the phone up while the staff looks: still the same read
    for (let second = 0; second < 5; second++) {
      await vi.advanceTimersByTimeAsync(1000);
      camera.show('qr-1');
    }
    backend.expectNone(CHECK_IN_URL);

    // Shown again after a while, it is a second read, and the gate says when it went in
    await vi.advanceTimersByTimeAsync(3500);
    camera.show('qr-1');
    expectRead('qr-1').flush(answer({ result: 'ALREADY_USED', ticketType: 'HALF' }));
    await settle();

    text = textOf(root);
    expect(text).toContain('Já usado');
    expect(text).toContain(
      `Entrou às ${formatDate('2027-03-20T15:05:00Z', 'HH:mm', 'pt-BR')} · Portão Norte`,
    );
    expect(text).not.toContain('Meia-entrada');
  });

  it('stops a ticket of another show and says which show it is for', async () => {
    const root = await open();
    await cameraOn(root);

    camera.show('qr-2');
    expectRead('qr-2').flush(
      answer({
        result: 'INVALID',
        reason: 'Este ingresso é de outro evento.',
        eventId: 'e-2',
        eventTitle: 'Sarau de Domingo',
        startsAt: '2027-03-21T19:00:00Z',
        sectorName: null,
        row: null,
        number: null,
        ticketType: null,
        checkedInAt: null,
        checkedInGate: null,
      }),
    );
    await settle();

    const text = textOf(root);
    expect(text).toContain('Inválido');
    expect(text).toContain('Este ingresso é de outro evento.');
    expect(text).toContain('Ingresso de Sarau de Domingo');
    expect(text).not.toContain('Fileira');
  });

  it('takes the code a USB reader types, Enter included', async () => {
    const root = await open();

    type(root.querySelector('#gate-code'), ' qr-9 ');
    button(root, 'Conferir').click();
    expectRead('qr-9').flush(answer({}));
    await settle();

    expect(textOf(root)).toContain('Válido');
    expect((root.querySelector('#gate-code') as HTMLInputElement).value).toBe('');
  });

  it('reads the same QR again at once when the answer got lost', async () => {
    const root = await open();
    await cameraOn(root);

    camera.show('qr-1');
    expectRead('qr-1').error(new ProgressEvent('error'), { status: 0 });
    await settle();
    expect(textOf(root)).toContain('Sem conexão');

    camera.show('qr-1');
    expectRead('qr-1').flush(answer({}));
    await settle();
    expect(textOf(root)).toContain('Válido');
    expect(textOf(root)).not.toContain('Sem conexão');
  });

  it('says why the camera did not open and keeps the code field', async () => {
    const root = await open();
    camera.refusal = CameraProblem.from({ name: 'NotAllowedError' });

    await cameraOn(root);

    expect(textOf(root)).toContain('O navegador não deixou usar a câmera');
    expect(root.querySelector('#gate-code')).not.toBeNull();
    expect(button(root, 'Ligar a câmera').disabled).toBe(false);
  });

  it('asks for a show again when the remembered one left the list', async () => {
    const root = await open({ eventId: 'gone', gate: 'Portão Norte' });

    expect(textOf(root)).toContain('O evento que este aparelho conferia não está mais na lista');
    expect((root.querySelector('#gate-name') as HTMLInputElement).value).toBe('Portão Norte');
  });
});
