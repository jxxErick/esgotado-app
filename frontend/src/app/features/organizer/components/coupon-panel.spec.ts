import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';
import { button, textOf, type } from '../../../../testing/dom';
import { PT_BR } from '../../../../testing/locale';
import { Coupon } from '../models/coupon';
import { CouponPanel } from './coupon-panel';

const URL = '/api/booking/events/e-1/coupons';

const COUPON: Coupon = {
  code: 'ESGOTADO10',
  percentOff: 10,
  maxUses: 50,
  used: 3,
  createdAt: '2026-12-19T15:00:00Z',
};

describe('CouponPanel', () => {
  let backend: HttpTestingController;

  async function render(coupons: Coupon[]) {
    TestBed.configureTestingModule({
      providers: [provideHttpClient(), provideHttpClientTesting(), ...PT_BR],
    });
    backend = TestBed.inject(HttpTestingController);
    const fixture = TestBed.createComponent(CouponPanel);
    fixture.componentRef.setInput('eventId', 'e-1');
    TestBed.tick();
    backend.expectOne(URL).flush(coupons);
    await fixture.whenStable();
    return { fixture, root: fixture.nativeElement as HTMLElement };
  }

  it('lists the coupons with the uses taken', async () => {
    const { root } = await render([COUPON]);

    expect(textOf(root.querySelector('table'))).toContain('ESGOTADO10 10% 3 de 50');
  });

  it('creates a coupon in capitals and adds it to the list', async () => {
    const { fixture, root } = await render([]);
    expect(textOf(root)).toContain('Nenhum cupom ainda.');

    type(root.querySelector('#new-coupon-code'), ' natal25 ');
    type(root.querySelector('#new-coupon-percent'), '25');
    type(root.querySelector('#new-coupon-uses'), '200');
    button(root, 'Criar cupom').click();
    const request = backend.expectOne(URL);
    expect(request.request.method).toBe('POST');
    expect(request.request.body).toEqual({ code: 'NATAL25', percentOff: 25, maxUses: 200 });
    request.flush({ code: 'NATAL25', percentOff: 25, maxUses: 200, used: 0, createdAt: '' });
    await fixture.whenStable();

    expect(textOf(root)).toContain('Cupom NATAL25 criado.');
    expect(textOf(root.querySelector('table'))).toContain('NATAL25 25% 0 de 200');
    expect((root.querySelector('#new-coupon-code') as HTMLInputElement).value).toBe('');
  });

  it('points at the wrong fields instead of sending', async () => {
    const { fixture, root } = await render([]);

    type(root.querySelector('#new-coupon-code'), 'dez off');
    type(root.querySelector('#new-coupon-percent'), '95');
    button(root, 'Criar cupom').click();
    await fixture.whenStable();

    backend.expectNone(URL);
    expect(textOf(root.querySelector('#new-coupon-code-error'))).toBe('Confira este campo.');
    expect(textOf(root.querySelector('#new-coupon-percent-error'))).toBe('O máximo é 90.');
  });

  it('shows why the booking refused the coupon', async () => {
    const { fixture, root } = await render([COUPON]);

    type(root.querySelector('#new-coupon-code'), 'ESGOTADO10');
    button(root, 'Criar cupom').click();
    backend.expectOne(URL).flush(
      {
        type: 'urn:soldout:problem:conflict',
        title: 'Conflito',
        status: 409,
        detail: 'Este evento já tem o cupom ESGOTADO10.',
      },
      { status: 409, statusText: 'Conflict' },
    );
    await fixture.whenStable();

    expect(textOf(root)).toContain('Este evento já tem o cupom ESGOTADO10.');
  });
});
