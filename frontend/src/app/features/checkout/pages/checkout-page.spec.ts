import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { Component } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { Router, provideRouter, withComponentInputBinding } from '@angular/router';
import { RouterTestingHarness } from '@angular/router/testing';
import { button, click, textOf, type } from '../../../../testing/dom';
import { PT_BR } from '../../../../testing/locale';
import { Hold } from '../models/hold';
import { CheckoutPage } from './checkout-page';

@Component({ selector: 'app-order-stub', template: 'pedido' })
class OrderStub {}

@Component({ selector: 'app-event-stub', template: 'evento' })
class EventStub {}

function holdOf(status: Hold['status'] = 'ACTIVE'): Hold {
  const options = [
    { type: 'FULL' as const, unitPrice: 180, serviceFee: 18, total: 198 },
    { type: 'HALF' as const, unitPrice: 90, serviceFee: 9, total: 99 },
  ];
  return {
    holdId: 'h-1',
    eventId: 'e-1',
    status,
    expiresAt: new Date(Date.now() + 9 * 60_000).toISOString(),
    total: 360,
    seats: [
      { seatId: 's-1', sectorName: 'Pista', row: 'A', number: 1, price: 180, options },
      { seatId: 's-2', sectorName: 'Pista', row: 'A', number: 2, price: 180, options },
    ],
    coupon: null,
  };
}

/** The same hold as the booking prices it with ESGOTADO10: 10% off each ticket, and the fee on what is left. */
function withTenPercentOff(hold: Hold): Hold {
  const options = [
    { type: 'FULL' as const, unitPrice: 162, serviceFee: 16.2, total: 178.2 },
    { type: 'HALF' as const, unitPrice: 81, serviceFee: 8.1, total: 89.1 },
  ];
  return {
    ...hold,
    seats: hold.seats.map((seat) => ({ ...seat, options })),
    coupon: { code: 'ESGOTADO10', percentOff: 10 },
  };
}

describe('CheckoutPage', () => {
  let backend: HttpTestingController;

  async function open(hold: Hold, orders: { orderId: string; holdId: string }[] = []) {
    TestBed.configureTestingModule({
      providers: [
        provideRouter(
          [
            { path: 'checkout/:holdId', component: CheckoutPage },
            { path: 'pedidos/:id', component: OrderStub },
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
    const harness = await RouterTestingHarness.create('/checkout/h-1');
    backend.expectOne('/api/booking/orders').flush(orders);
    backend.expectOne('/api/booking/holds/h-1').flush(hold);
    await harness.fixture.whenStable();
    return harness;
  }

  it('prices each seat as inteira or meia, as the booking priced them', async () => {
    const harness = await open(holdOf());
    expect(textOf(harness.routeNativeElement)).toMatch(/Total R\$ 396,00/);

    click(
      harness.routeNativeElement?.querySelectorAll<HTMLInputElement>('input[name="type-s-2"]')[1],
    );
    await harness.fixture.whenStable();

    const text = textOf(harness.routeNativeElement);
    expect(text).toMatch(/Ingressos R\$ 270,00/);
    expect(text).toMatch(/Taxa de serviço R\$ 27,00/);
    expect(text).toMatch(/Total R\$ 297,00/);
  });

  it('places the order with the ticket types and the payment method', async () => {
    const harness = await open(holdOf());
    click(
      harness.routeNativeElement?.querySelectorAll<HTMLInputElement>('input[name="type-s-2"]')[1],
    );
    click(
      harness.routeNativeElement?.querySelectorAll<HTMLInputElement>(
        'input[name="payment-method"]',
      )[1],
    );
    await harness.fixture.whenStable();

    button(harness.routeNativeElement, 'Fechar pedido').click();
    const request = backend.expectOne('/api/booking/orders');
    expect(request.request.method).toBe('POST');
    expect(request.request.body).toEqual({
      holdId: 'h-1',
      tickets: [
        { seatId: 's-1', type: 'FULL' },
        { seatId: 's-2', type: 'HALF' },
      ],
      paymentMethod: 'CARD',
    });
    request.flush({ orderId: 'o-1', holdId: 'h-1' });
    await harness.fixture.whenStable();

    expect(TestBed.inject(Router).url).toBe('/pedidos/o-1');
  });

  it('prices the order with a coupon and shows what it took off', async () => {
    const harness = await open(holdOf());

    type(harness.routeNativeElement?.querySelector('#coupon-code'), 'esgotado10');
    await harness.fixture.whenStable();
    button(harness.routeNativeElement, 'Aplicar').click();
    backend
      .expectOne('/api/booking/holds/h-1?coupon=esgotado10')
      .flush(withTenPercentOff(holdOf()));
    await harness.fixture.whenStable();

    const text = textOf(harness.routeNativeElement);
    expect(text).toContain('Cupom ESGOTADO10 aplicado: 10% de desconto em cada ingresso.');
    expect(text).toMatch(/Ingressos R\$ 360,00/);
    expect(text).toMatch(/Cupom ESGOTADO10 −R\$ 36,00/);
    expect(text).toMatch(/Taxa de serviço R\$ 32,40/);
    expect(text).toMatch(/Total R\$ 356,40/);

    button(harness.routeNativeElement, 'Fechar pedido').click();
    const order = backend.expectOne('/api/booking/orders');
    expect(order.request.body.couponCode).toBe('ESGOTADO10');
    order.flush({ orderId: 'o-1', holdId: 'h-1' });
    await harness.fixture.whenStable();
  });

  it('says under the field why the coupon did not apply', async () => {
    const harness = await open(holdOf());

    type(harness.routeNativeElement?.querySelector('#coupon-code'), 'acabou');
    await harness.fixture.whenStable();
    button(harness.routeNativeElement, 'Aplicar').click();
    backend.expectOne('/api/booking/holds/h-1?coupon=acabou').flush(
      {
        type: 'urn:soldout:problem:conflict',
        title: 'Conflito',
        status: 409,
        detail: 'O cupom ACABOU já foi usado todas as vezes.',
      },
      { status: 409, statusText: 'Conflict' },
    );
    await harness.fixture.whenStable();

    expect(textOf(harness.routeNativeElement?.querySelector('#coupon-error'))).toBe(
      'O cupom ACABOU já foi usado todas as vezes.',
    );
    expect(textOf(harness.routeNativeElement)).toMatch(/Total R\$ 396,00/);
  });

  it('takes the coupon off and goes back to the full prices', async () => {
    const harness = await open(holdOf());
    type(harness.routeNativeElement?.querySelector('#coupon-code'), 'ESGOTADO10');
    await harness.fixture.whenStable();
    button(harness.routeNativeElement, 'Aplicar').click();
    backend
      .expectOne('/api/booking/holds/h-1?coupon=ESGOTADO10')
      .flush(withTenPercentOff(holdOf()));
    await harness.fixture.whenStable();

    button(harness.routeNativeElement, 'Tirar cupom').click();
    await harness.fixture.whenStable();

    expect(textOf(harness.routeNativeElement)).toMatch(/Total R\$ 396,00/);
    button(harness.routeNativeElement, 'Fechar pedido').click();
    const order = backend.expectOne('/api/booking/orders');
    expect(order.request.body.couponCode).toBeUndefined();
    order.flush({ orderId: 'o-1', holdId: 'h-1' });
    await harness.fixture.whenStable();
  });

  it('goes straight to the order a hold already became', async () => {
    const harness = await open(holdOf('CONVERTED'), [{ orderId: 'o-7', holdId: 'h-1' }]);

    expect(harness.routeNativeElement).toBeTruthy();
    expect(TestBed.inject(Router).url).toBe('/pedidos/o-7');
  });

  it('explains a hold that is over and leads back to the map', async () => {
    const harness = await open(holdOf('EXPIRED'));

    const text = textOf(harness.routeNativeElement);
    expect(text).toContain('Reserva encerrada');
    expect(text).toContain('O tempo da reserva acabou');
    expect(harness.routeNativeElement?.querySelector('a[href="/eventos/e-1"]')).toBeTruthy();
  });

  it('lets the seats go', async () => {
    const harness = await open(holdOf());

    button(harness.routeNativeElement, 'Soltar assentos').click();
    const request = backend.expectOne('/api/booking/holds/h-1');
    expect(request.request.method).toBe('DELETE');
    request.flush(null, { status: 204, statusText: 'No Content' });
    await harness.fixture.whenStable();

    expect(TestBed.inject(Router).url).toBe('/eventos/e-1');
  });
});
