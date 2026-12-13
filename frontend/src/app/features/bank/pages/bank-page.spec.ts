import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';
import { provideRouter, withComponentInputBinding } from '@angular/router';
import { RouterTestingHarness } from '@angular/router/testing';
import { button, textOf } from '../../../../testing/dom';
import { PT_BR } from '../../../../testing/locale';
import { Charge } from '../models/charge';
import { BankPage } from './bank-page';

const CHARGE: Charge = {
  chargeId: 'c-1',
  reference: 'o-1',
  method: 'PIX',
  amount: 297,
  status: 'PENDING',
  pixCopyPaste: '000201...',
  merchantName: 'Esgotado Ingressos',
  createdAt: '2026-12-13T12:00:00Z',
  expiresAt: '2026-12-13T12:15:00Z',
  paidAt: null,
};

describe('BankPage', () => {
  let backend: HttpTestingController;

  async function open(): Promise<RouterTestingHarness> {
    TestBed.configureTestingModule({
      providers: [
        provideRouter(
          [{ path: 'banco/:chargeId', component: BankPage }],
          withComponentInputBinding(),
        ),
        provideHttpClient(),
        provideHttpClientTesting(),
        ...PT_BR,
      ],
    });
    backend = TestBed.inject(HttpTestingController);
    const harness = await RouterTestingHarness.create('/banco/c-1');
    backend.expectOne('/api/psp/charges/c-1').flush(CHARGE);
    await harness.fixture.whenStable();
    return harness;
  }

  it('pays the Pix in one tap', async () => {
    const harness = await open();
    expect(textOf(harness.routeNativeElement)).toContain('Esgotado Ingressos');

    button(harness.routeNativeElement, 'Pagar R$').click();
    const request = backend.expectOne('/api/psp/charges/c-1/pay');
    expect(request.request.method).toBe('POST');
    request.flush({ ...CHARGE, status: 'PAID', paidAt: '2026-12-13T12:01:00Z' });
    await harness.fixture.whenStable();

    expect(textOf(harness.routeNativeElement)).toContain('Pix enviado!');
  });

  it('shows the charge as it is when it closed in the meantime', async () => {
    const harness = await open();

    button(harness.routeNativeElement, 'Pagar R$').click();
    backend
      .expectOne('/api/psp/charges/c-1/pay')
      .flush(
        { title: 'Conflito', status: 409, detail: 'Essa cobrança venceu.' },
        { status: 409, statusText: 'Conflict' },
      );
    const reload = await vi.waitFor(() => backend.expectOne('/api/psp/charges/c-1'));
    reload.flush({ ...CHARGE, status: 'EXPIRED' });
    await harness.fixture.whenStable();

    expect(textOf(harness.routeNativeElement)).toContain('Essa cobrança venceu.');
    expect(harness.routeNativeElement?.querySelector('button.pay')).toBeNull();
  });
});
