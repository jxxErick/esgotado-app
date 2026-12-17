import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { RouterTestingHarness } from '@angular/router/testing';
import { button, click, textOf, type } from '../../../../testing/dom';
import { PT_BR } from '../../../../testing/locale';
import { CALM, ChaosMode } from '../models/chaos';
import { ChaosPage } from './chaos-page';

const CHAOS_URL = '/api/psp/chaos';
const CALM_MODE: ChaosMode = { ...CALM, active: false };

describe('ChaosPage', () => {
  let backend: HttpTestingController;

  async function open(mode: ChaosMode): Promise<HTMLElement> {
    TestBed.configureTestingModule({
      providers: [
        provideRouter([{ path: 'admin/caos', component: ChaosPage }]),
        provideHttpClient(),
        provideHttpClientTesting(),
        ...PT_BR,
      ],
    });
    backend = TestBed.inject(HttpTestingController);
    const harness = await RouterTestingHarness.create('/admin/caos');
    backend.expectOne(CHAOS_URL).flush(mode);
    await harness.fixture.whenStable();
    return harness.routeNativeElement as HTMLElement;
  }

  function field(root: HTMLElement, id: string): HTMLInputElement {
    return root.querySelector(`#${id}`) as HTMLInputElement;
  }

  afterEach(() => backend.verify());

  it('shows the chaos in use, in words and in the form', async () => {
    const root = await open({
      latencyMs: 800,
      errorRate: 0.3,
      duplicateWebhooks: true,
      webhookDelaySeconds: 45,
      cardDeclineRate: 0.07,
      active: true,
    });

    expect(textOf(root.querySelector('[role="status"]'))).toBe(
      'Caos ligado 800 ms de latência · 30% das chamadas falham · webhooks 45 s atrasados ·' +
        ' webhooks em dobro · 7% dos cartões recusados',
    );
    expect(field(root, 'chaos-latency').value).toBe('800');
    expect(field(root, 'chaos-errors').value).toBe('30');
    expect(field(root, 'chaos-delay').value).toBe('45');
    expect(field(root, 'chaos-declines').value).toBe('7');
    expect((root.querySelector('input[type="checkbox"]') as HTMLInputElement).checked).toBe(true);
  });

  it('applies the whole mode, with the percentages as shares', async () => {
    const root = await open(CALM_MODE);
    expect(textOf(root.querySelector('[role="status"]'))).toContain('Banco calmo');

    type(field(root, 'chaos-latency'), '4000');
    type(field(root, 'chaos-errors'), '50');
    type(field(root, 'chaos-delay'), '90');
    click(root.querySelector('input[type="checkbox"]'));
    type(field(root, 'chaos-declines'), '7');
    button(root, 'Aplicar').click();

    const change = backend.expectOne(CHAOS_URL);
    expect(change.request.method).toBe('PUT');
    expect(change.request.body).toEqual({
      latencyMs: 4000,
      errorRate: 0.5,
      duplicateWebhooks: true,
      webhookDelaySeconds: 90,
      cardDeclineRate: 0.07,
    });
    change.flush({ ...change.request.body, active: true });
    await vi.waitFor(() => expect(textOf(root)).toContain('Caos aplicado'));
    expect(textOf(root.querySelector('[role="status"]'))).toContain('4.000 ms de latência');
  });

  it('turns the chaos off in one click', async () => {
    const root = await open({ ...CALM, errorRate: 1, active: true });

    button(root, 'Desligar o caos').click();

    const change = backend.expectOne(CHAOS_URL);
    expect(change.request.body).toEqual(CALM);
    change.flush(CALM_MODE);
    await vi.waitFor(() => expect(textOf(root)).toContain('Caos desligado'));
    expect(textOf(root.querySelector('[role="status"]'))).toContain('Banco calmo');
    expect(field(root, 'chaos-errors').value).toBe('0');
  });

  it('keeps a share above 100% from the bank', async () => {
    const root = await open(CALM_MODE);

    type(field(root, 'chaos-errors'), '150');
    button(root, 'Aplicar').click();
    await vi.waitFor(() => expect(textOf(root)).toContain('O máximo é 100.'));

    backend.expectNone(CHAOS_URL);
  });

  it('says what went wrong when the bank does not take the change', async () => {
    const root = await open(CALM_MODE);

    button(root, 'Aplicar').click();
    backend
      .expectOne(CHAOS_URL)
      .flush(
        { title: 'Acesso negado', status: 403, detail: 'Só um admin muda o modo caos.' },
        { status: 403, statusText: 'Forbidden' },
      );

    await vi.waitFor(() =>
      expect(textOf(root.querySelector('[role="alert"]'))).toContain('Acesso negado'),
    );
  });
});
