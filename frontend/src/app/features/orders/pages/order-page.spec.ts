import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';
import { provideRouter, withComponentInputBinding } from '@angular/router';
import { RouterTestingHarness } from '@angular/router/testing';
import { textOf } from '../../../../testing/dom';
import { PT_BR } from '../../../../testing/locale';
import { Order, OrderStatus } from '../models/order';
import { Payment } from '../models/payment';
import { OrderPage } from './order-page';

const ORDER_URL = '/api/booking/orders/o-1';
const PAYMENT_URL = '/api/payments/orders/o-1';

function orderOf(status: OrderStatus, changes: Partial<Order> = {}): Order {
  return {
    orderId: 'o-1',
    holdId: 'h-1',
    eventId: 'e-1',
    eventTitle: 'Noite do Rock',
    startsAt: '2027-03-20T23:00:00Z',
    status,
    paymentMethod: 'PIX',
    totalAmount: 297,
    couponCode: null,
    ticketEmail: null,
    expiresAt: new Date(Date.now() + 15 * 60_000).toISOString(),
    createdAt: new Date().toISOString(),
    confirmedAt: null,
    items: [
      {
        seatId: 's-1',
        sectorName: 'Pista',
        row: 'A',
        number: 1,
        ticketType: 'FULL',
        unitPrice: 180,
        serviceFee: 18,
        total: 198,
      },
      {
        seatId: 's-2',
        sectorName: 'Pista',
        row: 'A',
        number: 2,
        ticketType: 'HALF',
        unitPrice: 90,
        serviceFee: 9,
        total: 99,
      },
    ],
    ...changes,
  };
}

const PAYMENT: Payment = {
  paymentId: 'p-1',
  orderId: 'o-1',
  status: 'AWAITING_PAYMENT',
  method: 'PIX',
  amount: 297,
  chargeId: 'c-1',
  pixCopyPaste: '00020126580014br.gov.bcb.pix0136c-1',
  expiresAt: new Date(Date.now() + 15 * 60_000).toISOString(),
  approvedAt: null,
};

describe('OrderPage', () => {
  let backend: HttpTestingController;

  afterEach(() => vi.useRealTimers());

  async function open(): Promise<RouterTestingHarness> {
    TestBed.configureTestingModule({
      providers: [
        provideRouter([{ path: 'pedidos/:id', component: OrderPage }], withComponentInputBinding()),
        provideHttpClient(),
        provideHttpClientTesting(),
        ...PT_BR,
      ],
    });
    backend = TestBed.inject(HttpTestingController);
    const harness = await RouterTestingHarness.create('/pedidos/o-1');
    // The page asks again on its own clock: from here on the test moves it
    vi.useFakeTimers();
    return harness;
  }

  /** Lets the answers land and the page render. */
  async function settle(): Promise<void> {
    await vi.advanceTimersByTimeAsync(0);
    TestBed.tick();
  }

  async function waitRound(): Promise<void> {
    await vi.advanceTimersByTimeAsync(2000);
    TestBed.tick();
  }

  it('waits for the Pix, shows it, and confirms by itself once the bank pays', async () => {
    const harness = await open();
    backend.expectOne(ORDER_URL).flush(orderOf('PENDING_PAYMENT'));
    backend.expectOne(PAYMENT_URL).flush(null, { status: 404, statusText: 'Not Found' });
    await settle();
    expect(textOf(harness.routeNativeElement)).toContain('Gerando o Pix');

    await waitRound();
    backend.expectOne(ORDER_URL).flush(orderOf('PENDING_PAYMENT'));
    backend.expectOne(PAYMENT_URL).flush(PAYMENT);
    await settle();
    const root = harness.routeNativeElement;
    expect(root?.querySelector('app-qr-code svg')).toBeTruthy();
    expect(root?.querySelector('textarea')?.value).toBe(PAYMENT.pixCopyPaste);
    expect(root?.querySelector('a[href="/banco/c-1"]')?.getAttribute('target')).toBe('_blank');

    await waitRound();
    backend.expectNone(PAYMENT_URL);
    backend.expectOne(ORDER_URL).flush(orderOf('CONFIRMED'));
    await settle();
    expect(textOf(harness.routeNativeElement)).toContain('Pagamento aprovado!');

    await waitRound();
    await waitRound();
    backend.expectNone(ORDER_URL);
  });

  it('explains a payment the bank refused', async () => {
    const harness = await open();
    backend.expectOne(ORDER_URL).flush(orderOf('CANCELLED'));
    backend.expectOne(PAYMENT_URL).flush({ ...PAYMENT, status: 'DECLINED' });
    await settle();

    expect(textOf(harness.routeNativeElement)).toContain('O banco recusou o pagamento');
    await waitRound();
    backend.expectNone(ORDER_URL);
  });

  it('names the coupon the prices were taken with', async () => {
    const harness = await open();
    backend.expectOne(ORDER_URL).flush(orderOf('CONFIRMED', { couponCode: 'ESGOTADO10' }));
    backend.expectOne(PAYMENT_URL).flush({ ...PAYMENT, status: 'APPROVED' });
    await settle();

    expect(textOf(harness.routeNativeElement)).toContain('Preços com o cupom ESGOTADO10');
  });

  it('says where the tickets also go once the order is paid', async () => {
    const harness = await open();
    backend
      .expectOne(ORDER_URL)
      .flush(orderOf('CONFIRMED', { ticketEmail: 'cliente@example.com' }));
    backend.expectOne(PAYMENT_URL).flush({ ...PAYMENT, status: 'APPROVED' });
    await settle();

    expect(textOf(harness.routeNativeElement)).toContain(
      'Eles também vão por e-mail para cliente@example.com',
    );
  });

  it('promises no e-mail to a login without a confirmed address', async () => {
    const harness = await open();
    backend.expectOne(ORDER_URL).flush(orderOf('CONFIRMED'));
    backend.expectOne(PAYMENT_URL).flush({ ...PAYMENT, status: 'APPROVED' });
    await settle();

    const text = textOf(harness.routeNativeElement);
    expect(text).toContain('Seus ingressos já estão em Meus ingressos');
    expect(text).not.toContain('e-mail');
  });

  it('promises no e-mail before the payment', async () => {
    const harness = await open();
    backend
      .expectOne(ORDER_URL)
      .flush(orderOf('PENDING_PAYMENT', { ticketEmail: 'cliente@example.com' }));
    backend.expectOne(PAYMENT_URL).flush(PAYMENT);
    await settle();

    expect(textOf(harness.routeNativeElement)).not.toContain('cliente@example.com');
  });

  it('stops at an order of someone else', async () => {
    const harness = await open();
    backend
      .expectOne(ORDER_URL)
      .flush(
        { title: 'Pedido não encontrado', status: 404, detail: 'Não achamos esse pedido.' },
        { status: 404, statusText: 'Not Found' },
      );
    backend.expectOne(PAYMENT_URL).flush(null, { status: 404, statusText: 'Not Found' });
    await settle();

    expect(textOf(harness.routeNativeElement)).toContain('Não achamos esse pedido.');
    await waitRound();
    backend.expectNone(ORDER_URL);
  });
});
